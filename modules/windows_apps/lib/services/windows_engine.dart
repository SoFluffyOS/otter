import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:otter_windows_apps/services/windows_drives.dart';
import 'package:otter_windows_apps/services/windows_folders.dart';
import 'package:wayland_server/wayland_server.dart'
    show Transport, UnixSocketTransport;

/// Runs Windows.
abstract interface class WindowsEngine {
  /// Starts Windows with a screen of [width] by [height] pixels, [dpi] of
  /// them to the inch.
  Future<WindowsRun> start({
    required int width,
    required int height,
    required int dpi,
  });
}

/// Windows, while it runs.
abstract interface class WindowsRun {
  /// Opens another link to it. Throws while it starts.
  Future<Transport> connect();

  /// Ends with Windows, giving the engine's exit code.
  Future<int> get ended;

  Future<void> stop();
}

/// Gives one of the engine's own Windows programs, such as `pntshell.exe`,
/// or null when this build has none.
typedef GuestProgram = Future<Uint8List?> Function(String name);

/// PocketNT: Windows' own files on top of Linux, without a virtual machine.
class PocketNtEngine implements WindowsEngine {
  PocketNtEngine(
    this.folders,
    this.libraries, {
    this.guest,
    this.drives,
    this.log = false,
  });

  final WindowsFolders folders;

  /// Where Android put the engine, the one place it may run from.
  final String libraries;
  final GuestProgram? guest;

  /// The device's files Windows gets.
  final WindowsDrives? drives;

  /// Whether the engine keeps a log beside Windows, for development. It can
  /// hold window titles, so a release doesn't write one.
  final bool log;

  String get _kernel => '$libraries/libpocketnt.so';
  static var _count = 0;

  /// What the graphics chip can do, once asked.
  Map<String, String>? _graphics;

  @override
  Future<WindowsRun> start({
    required int width,
    required int height,
    required int dpi,
  }) async {
    await killStrays();
    await updateGuests();
    await Directory(folders.temporary).create(recursive: true);
    final name = 'otter-windows.$pid.${_count++}';
    final process = await Process.start(
      _kernel,
      [
        '--root', folders.root, //
        if (log) ...['--log', folders.log, '-v'],
        ...?drives?.take(),
        '--no-console',
        '--session', name,
      ],
      workingDirectory: folders.windows,
      environment: {
        'TMPDIR': folders.temporary,
        'POCKETNT_SCREEN_SIZE': '${width}x$height',
        'POCKETNT_PRIVATE_GROUP': '1',
        'POCKETNT_DPI': '$dpi',
        'POCKETNT_LOG_LIMIT': '2000000',
        'POCKETNT_SERVICES': _services,
        ...await (_graphicsNow()),
      },
    );
    // What it prints may name files and windows, so it isn't kept.
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    return _Run(this, process, name);
  }

  /// Services that start when a program needs them (3) or never (4), as
  /// PocketNT sets them when nothing was changed.
  static const _services =
      'msiserver=3,VSS=3,swprv=3,AppXSvc=3,ClipSVC=3,InstallService=3,'
      'LicenseManager=3,Themes=3,Winmgmt=3,EventLog=3,fdPHost=4,SSDPSRV=4,'
      'WerSvc=4,lfsvc=4,PhoneSvc=4,WbioSrvc=4';

  Future<Map<String, String>> _graphicsNow() async =>
      _graphics ??= graphicsFor(await _probe());

  /// The environment for a graphics chip that answered [said]. Without one
  /// that fits, Windows draws with the processor.
  static Map<String, String> graphicsFor(String said) => {
    if (!said.trimRight().endsWith('\nok')) 'POCKETNT_GPU': '0',
    if (said.contains('[gpu] draws the older way\n')) 'POCKETNT_GPU_OLD': '1',
  };

  /// Tries the graphics chip in a program of its own: a driver may crash or
  /// hang.
  Future<String> _probe() async {
    try {
      final process = await Process.start('$libraries/libpntgpu.so', [
        '--probe',
      ]);
      final late = Timer(
        const Duration(seconds: 10),
        () => process.kill(ProcessSignal.sigkill),
      );
      const text = Utf8Decoder(allowMalformed: true);
      final (notes, said) = await (
        process.stderr.transform(text).join(),
        process.stdout.transform(text).join(),
      ).wait;
      late.cancel();
      return '$notes\n$said';
    } on Exception {
      return '';
    }
  }

  /// Puts the engine's own programs into Windows, where they are missing or
  /// of another version.
  Future<void> updateGuests() async {
    final guest = this.guest;
    if (guest == null) return;
    for (final (folder, name, asset) in _guests) {
      final directory = '${folders.root}/Windows/$folder';
      if (!await Directory(directory).exists()) continue;
      final program = await guest(asset);
      if (program == null) continue;
      final file = File('$directory/$name');
      if (await file.exists() && _same(await file.readAsBytes(), program)) {
        continue;
      }
      final part = File('${file.path}.new');
      await part.writeAsBytes(program);
      await part.rename(file.path);
    }
  }

  static final _guests = [
    for (final name in const ['d3d', 'audio', 'sxs', 'ui', 'gl']) ...[
      ('System32', 'pnt$name.dll', 'pnt$name.dll'),
      ('System32', 'pnt${name}64.dll', 'pnt${name}64.dll'),
      // Where 32-bit programs look for the same names.
      ('SysWOW64', 'pnt$name.dll', 'pnt${name}32.dll'),
    ],
    ('System32', 'pntshell.exe', 'pntshell.exe'),
    ('SysWOW64', 'pntshell.exe', 'pntshell.exe'),
  ];

  static bool _same(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Ends engine processes an Otter that is gone left behind.
  Future<void> killStrays() async {
    final proc = Directory('/proc');
    if (!await proc.exists()) return;
    await for (final entry in proc.list(followLinks: false)) {
      final id = int.tryParse(entry.path.split('/').last);
      if (id == null || id == pid) continue;
      try {
        final program = await Link('${entry.path}/exe').target();
        if (program == _kernel || program == '$libraries/libpntsetup.so') {
          Process.killPid(id, ProcessSignal.sigkill);
        }
      } on FileSystemException {
        // Not ours, or gone meanwhile.
      }
    }
  }
}

class _Run implements WindowsRun {
  _Run(this.engine, this.process, this.name) : ended = process.exitCode;

  final PocketNtEngine engine;
  final Process process;

  /// The socket's, which has no file.
  final String name;

  @override
  final Future<int> ended;

  @override
  Future<Transport> connect() async => UnixSocketTransport(
    await RawSocket.connect(
      InternetAddress('@$name', type: InternetAddressType.unix),
      0,
    ),
  );

  @override
  Future<void> stop() async {
    process.kill();
    await ended.timeout(
      const Duration(seconds: 2),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return ended;
      },
    );
    await engine.killStrays();
  }
}
