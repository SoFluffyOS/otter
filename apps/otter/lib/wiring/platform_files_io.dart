import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:fluffy_local_files/fluffy_local_files.dart';
import 'package:otter/wiring/platform_files.dart';
import 'package:otter/wiring/platform_open_io.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';
import 'package:path/path.dart' as p;

Future<PlatformFiles?> loadPlatformFiles() async {
  try {
    if (Platform.isAndroid) return await AndroidFiles.load();
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return DesktopFiles.load();
    }
  } catch (_) {
    // Files falls back to the bundled samples rather than keep Otter from
    // starting.
  }
  return null;
}

/// The usual folders of [sources], and each source as a whole.
List<HostFolder> _foldersOf(Iterable<FileSource> sources) => [
  for (final source in sources.whereType<LocalFileSource>()) ...[
    for (final place in source.places)
      HostFolder(
        path: place.id.value,
        name: p.basename(place.id.value),
        labelOf: () => placeLabel(place),
        icon: placeIcon(place.icon),
      ),
    HostFolder(
      path: source.rootPath,
      name: switch (source.id) {
        AndroidFiles.phoneId => 'Phone',
        const SourceId('home') => 'Home',
        _ => source.label,
      },
      labelOf: () => source.label,
      icon: sourceIcon(source),
    ),
  ],
];

/// What Android shows of files: a video's frame, a song's cover, a PDF's first
/// page, an app's icon, and photos in a format that Flutter doesn't read.
class AndroidPictures implements FilePictures {
  const AndroidPictures();

  @override
  bool has(FileEntry entry) => switch (entry.kind) {
    FileKind.video || FileKind.audio => true,
    _ => const {'heic', 'heif', 'pdf', 'apk'}.contains(entry.extension),
  };

  @override
  Future<Uint8List?> picture(ResourceId id, int side) => AndroidFiles._channel
      .invokeMethod<Uint8List>('picture', {'path': id.value, 'side': side});
}

/// Otter's own folder, which needs no permission, and the shared phone
/// storage and memory cards, which need All files access.
class AndroidFiles extends PlatformFiles {
  AndroidFiles._(this._otter, this._phone, this._phoneTrash, this._granted);

  static const _channel = MethodChannel('dev.sofluffy.otter/files');
  static const phoneId = SourceId('phone');

  static Future<AndroidFiles> load() async {
    final info = await _read();
    final app = info['app'] as String;
    final files = Directory(p.join(app, 'Files'))..createSync(recursive: true);
    final otter = LocalFileSource(
      id: const SourceId('otter'),
      label: 'Otter',
      kind: SourceKind.app,
      rootPath: files.path,
      trashStrategy: FolderTrash(p.join(app, 'Trash')),
      pictures: const AndroidPictures(),
    );
    return AndroidFiles._(
      otter,
      info['phone'] as String,
      info['phoneTrash'] as String?,
      info['granted'] == true,
    );
  }

  static Future<Map<String, Object?>> _read() async =>
      await _channel.invokeMapMethod<String, Object?>('storage') ?? const {};

  final LocalFileSource _otter;
  final String _phone;
  final String? _phoneTrash;
  FileWorkspace? _workspace;
  late LocalFileSource _phoneSource = _sharedPhone();
  final _volumes = <SourceId>{};
  bool _granted;

  LocalFileSource _sharedPhone() => LocalFileSource(
    id: phoneId,
    label: 'This phone',
    labelOf: () => otterDesktopL10n().filesThisPhone,
    rootPath: _phone,
    places: _granted ? LocalPlaces.androidFolders(_phone) : const [],
    trashStrategy: _phoneTrash == null ? null : FolderTrash(_phoneTrash),
    pictures: const AndroidPictures(),
  );

  @override
  List<FileSource> get sources => [_phoneSource, _otter];

  /// In Otter's own folder, which needs no permission.
  @override
  String get notes => p.join(_otter.root.value, 'Notes');

  @override
  HostFolders get folders => HostFolders(
    _foldersOf([
      for (final source in _workspace?.sources ?? sources)
        if (_granted || source.id == _otter.id) source,
    ]),
    allowAccess: _granted ? null : _requestAccess,
  );

  @override
  List<WindowsDrive> get drives => [
    if (_granted)
      for (final source
          in (_workspace?.sources ?? sources).whereType<LocalFileSource>())
        if (source.id != _otter.id) WindowsDrive(source.rootPath, source.label),
  ];

  Future<void> _requestAccess() => _channel.invokeMethod<void>('requestAccess');

  @override
  void attach(FileWorkspace workspace) {
    _workspace = workspace;
    _report();
    // Memory cards only show once access is allowed.
    unawaited(recheck());
  }

  void _report() {
    final workspace = _workspace;
    if (workspace == null) return;
    workspace.setStatus(
      phoneId,
      _granted
          ? const SourceStatus.ready()
          : SourceStatus.needsAccess(fix: _requestAccess),
    );
  }

  @override
  Future<void> recheck() async {
    final workspace = _workspace;
    if (workspace == null) return;
    final info = await _read();
    final granted = info['granted'] == true;
    if (granted != _granted) {
      _granted = granted;
      // The standard folders only show once Otter can see them.
      _phoneSource = _sharedPhone();
      workspace.addSource(_phoneSource);
      _report();
    }

    final volumes = {
      if (granted)
        for (final volume in (info['volumes'] as List<Object?>? ?? const []))
          if (volume case {'id': final String id, 'path': final String path})
            SourceId('volume-$id'): (path, volume['label'] as String? ?? id),
    };
    for (final id in _volumes.difference(volumes.keys.toSet())) {
      workspace.removeSource(id);
    }
    for (final MapEntry(key: id, value: (path, label)) in volumes.entries) {
      if (_volumes.contains(id)) continue;
      workspace.addSource(
        LocalFileSource(
          id: id,
          label: label,
          kind: SourceKind.removable,
          rootPath: path,
          pictures: const AndroidPictures(),
        ),
      );
    }
    _volumes
      ..clear()
      ..addAll(volumes.keys);
  }

  @override
  Future<bool> open(FileRef file) async {
    final source = file.source;
    if (opensInOtter(file) || source is! LocalFileSource) return false;
    return _openInApp(file);
  }

  static Future<bool> _openInApp(FileRef file) async =>
      await _channel.invokeMethod<bool>('open', {'path': file.id.value}) ??
      false;

  @override
  List<FileProgram> programsFor(FileRef file) => [
    if (file.source is LocalFileSource)
      FileProgram(
        label: otterDesktopL10n().filesAndroidApp,
        open: () async => await _openInApp(file)
            ? null
            : otterDesktopL10n().filesNoAndroidApp,
      ),
  ];

  @override
  FileSharer get share => (files) async {
    final sent = await _channel.invokeMethod<bool>('share', {
      'paths': [for (final file in files) file.id.value],
    });
    return sent ?? false ? null : otterDesktopL10n().filesCantShare;
  };
}

/// The home folder with the system trash, plus every drive or mounted
/// volume, on Windows, Linux and macOS.
class DesktopFiles extends PlatformFiles {
  DesktopFiles._(this._home);

  static DesktopFiles? load() {
    final home = LocalPlaces.homePath();
    if (home == null) return null;
    return DesktopFiles._(
      LocalFileSource(
        id: const SourceId('home'),
        label: 'Home',
        labelOf: () => otterDesktopL10n().filesHome,
        rootPath: home,
        places: LocalPlaces.knownFolders(home),
        trashStrategy: TrashStrategy.system(),
      ),
    );
  }

  final LocalFileSource _home;
  final _volumes = <SourceId, LocalFileSource>{};
  FileWorkspace? _workspace;

  @override
  List<FileSource> get sources => [_home];

  @override
  String get notes {
    final documents = _home.places
        .where((place) => place.icon == PlaceIcon.documents)
        .firstOrNull;
    return p.join((documents?.id ?? _home.root).value, 'Otter Notes');
  }

  @override
  HostFolders get folders =>
      HostFolders(_foldersOf(_workspace?.sources ?? sources));

  @override
  List<WindowsDrive> get drives => const [];

  @override
  void attach(FileWorkspace workspace) {
    _workspace = workspace;
    _scan(workspace);
  }

  @override
  Future<void> recheck() async {
    final workspace = _workspace;
    if (workspace != null) _scan(workspace);
  }

  void _scan(FileWorkspace workspace) {
    final found = <SourceId, LocalVolume>{
      for (final volume in LocalPlaces.volumes())
        SourceId('volume-${volume.path}'): volume,
    };
    for (final id in [..._volumes.keys]) {
      if (found.containsKey(id)) continue;
      _volumes.remove(id);
      workspace.removeSource(id);
    }
    for (final MapEntry(key: id, value: volume) in found.entries) {
      if (_volumes.containsKey(id)) continue;
      final source = LocalFileSource(
        id: id,
        label: volume.label,
        labelOf: () => volumeName(volume),
        kind: volume.kind,
        rootPath: volume.path,
        // The Recycle Bin covers fixed drives. Elsewhere a deleted item on
        // a volume is gone, after the browser asks.
        trashStrategy: Platform.isWindows && volume.kind == SourceKind.device
            ? TrashStrategy.system()
            : null,
      );
      _volumes[id] = source;
      workspace.addSource(source);
    }
  }

  @override
  Future<bool> open(FileRef file) async {
    if (opensInOtter(file) || file.source is! LocalFileSource) return false;
    return openOutside(file.id.value);
  }

  @override
  List<FileProgram> programsFor(FileRef file) => [
    if (file.source is LocalFileSource)
      FileProgram(
        label: otterDesktopL10n().filesSystemProgram,
        open: () async => await openOutside(file.id.value)
            ? null
            : otterDesktopL10n().filesNoSystemProgram,
      ),
  ];
}

/// [volume]'s name in the language on screen: its own name, or what kind
/// of drive it is when it has none, with its letter on Windows.
@visibleForTesting
String volumeName(LocalVolume volume) {
  final l10n = filesL10n();
  final kind = switch (volume.unnamed) {
    null => null,
    DriveType.disk => l10n.filesDriveLocal,
    DriveType.usb => l10n.filesDriveUsb,
    DriveType.network => l10n.filesDriveNetwork,
    DriveType.disc => l10n.filesDriveDisc,
  };
  if (kind == null) return volume.label;
  final letter = volume.letter;
  return letter == null ? kind : l10n.filesDriveLetter(kind, letter);
}
