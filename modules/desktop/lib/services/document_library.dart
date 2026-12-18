import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:otter_desktop/l10n/l10n.dart';

/// App-bundled, read-only samples for builds without a file system, such as
/// the web. Item IDs are independent of both the displayed names and the
/// asset bundle's internal paths.
class DocumentLibrary extends FileSource {
  DocumentLibrary({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  static const _root = ResourceId('samples');
  static const _documents = ResourceId('group-a');
  static const _trips = ResourceId('group-b');
  static const _archive = ResourceId('group-c');

  static const _folders = <ResourceId, (String, List<ResourceId>)>{
    _root: (
      'Samples',
      [
        _documents,
        _trips,
        _archive,
        ResourceId('note-a'),
        ResourceId('note-b'),
        ResourceId('note-d'),
      ],
    ),
    _documents: ('Documents', [ResourceId('note-c'), ResourceId('note-f')]),
    _trips: ('Trips', [ResourceId('note-e')]),
    _archive: ('Archive', []),
  };

  static const _files = <ResourceId, (String, String)>{
    ResourceId('note-a'): ('Welcome.txt', 'welcome.txt'),
    ResourceId('note-b'): ('Shortcuts.txt', 'shortcuts.txt'),
    ResourceId('note-c'): ('Ideas.txt', 'ideas.txt'),
    ResourceId('note-d'): ('Packing list.txt', 'packing.txt'),
    ResourceId('note-e'): ('Day trip.txt', 'day_trip.txt'),
    ResourceId('note-f'): ('Field notes.txt', 'field_notes.txt'),
  };

  @override
  SourceId get id => const SourceId('samples');

  /// The place's name follows the language on screen. The folders and
  /// files inside keep their English names, like any file's.
  @override
  String get label => otterDesktopL10n().filesSamples;

  @override
  SourceKind get kind => SourceKind.app;

  @override
  Set<FileCapability> get capabilities => const {
    FileCapability.browse,
    FileCapability.read,
  };

  @override
  ResourceId get root => _root;

  Future<ByteData> _load(ResourceId id) {
    final file = _files[id];
    if (file == null) throw FileProblem(FileProblemKind.notFound, id);
    return _bundle.load('packages/otter_desktop/assets/documents/${file.$2}');
  }

  @override
  Future<FileEntry> stat(ResourceId id) async {
    if (_folders[id] case (final name, _)) {
      return FileEntry(id: id, name: name, folder: true);
    }
    final file = _files[id];
    if (file == null) throw FileProblem(FileProblemKind.notFound, id);
    final data = await _load(id);
    return FileEntry(
      id: id,
      name: file.$1,
      folder: false,
      size: data.lengthInBytes,
    );
  }

  @override
  Future<List<FileEntry>> list(ResourceId folder) async {
    final children = _folders[folder]?.$2;
    if (children == null) throw FileProblem(FileProblemKind.notFound, folder);
    return Future.wait(children.map(stat));
  }

  @override
  Future<List<FileEntry>> ancestors(ResourceId id) async {
    final trail = [await stat(id)];
    var child = id;
    while (child != _root) {
      final parent = _folders.entries
          .firstWhere((entry) => entry.value.$2.contains(child))
          .key;
      trail.insert(0, await stat(parent));
      child = parent;
    }
    return trail;
  }

  @override
  Stream<List<int>> openRead(ResourceId id) async* {
    final data = await _load(id);
    yield data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
}
