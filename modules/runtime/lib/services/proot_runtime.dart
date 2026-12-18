import 'dart:io';

import 'package:otter_runtime/services/debian/guest_paths.dart';
import 'package:otter_runtime/services/fake_proc.dart';
import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/proot_binary.dart';
import 'package:otter_runtime/services/process_run.dart';

/// The folder commands start in inside Debian.
const debianHome = '/root';

/// Where Debian's programs look for the Wayland socket, `XDG_RUNTIME_DIR`.
const debianRuntimeFolder = '/run/user/0';

/// What tells programs with windows to draw them through Otter's Wayland
/// socket in [debianRuntimeFolder], and those that only speak X11 through
/// Xwayland, which Otter runs at display `:0`.
const waylandEnvironment = [
  'XDG_RUNTIME_DIR=$debianRuntimeFolder',
  'WAYLAND_DISPLAY=wayland-0',
  'DISPLAY=:0',
  'GDK_BACKEND=wayland',
  // There is no GPU: GTK 4's default renders through Mesa's software GL,
  // which took 3.7 times the CPU of cairo scrolling a list on a Pixel 7.
  'GSK_RENDERER=cairo',
  'QT_QPA_PLATFORM=wayland',
  'SDL_VIDEODRIVER=wayland',
  'MOZ_ENABLE_WAYLAND=1',
  // Java doesn't know Otter's window manager and would keep Swing windows
  // at their first size: Otter doesn't reparent them.
  '_JAVA_AWT_WM_NONREPARENTING=1',
];

/// PRoot's arguments that run [command] in the Linux root at [root], in
/// the guest folder [folder], as root. Only the device's own `/dev`,
/// `/proc` and `/sys` show through: shared storage isn't bound. With
/// [runtimeFolder], that host folder is Debian's [debianRuntimeFolder] and
/// programs get the [waylandEnvironment]. With [sharedMemory], that host
/// folder is Debian's `/dev/shm`, which Android doesn't have and programs
/// that share memory by name (`shm_open`, `sem_open`) need.
List<String> prootArguments({
  required String root,
  required String folder,
  required List<String> command,
  bool linkToSymlink = true,
  List<(String, String)> binds = const [],
  String? runtimeFolder,
  String? sharedMemory,
}) => [
  '-0',
  if (linkToSymlink) '--link2symlink',
  '--kill-on-exit',
  '-r',
  root,
  '-w',
  folder,
  for (final bound in const ['/dev', '/proc', '/sys']) ...['-b', bound],
  for (final (host, guest) in binds) ...['-b', '$host:$guest'],
  if (runtimeFolder != null) ...['-b', '$runtimeFolder:$debianRuntimeFolder'],
  if (sharedMemory != null) ...['-b', '$sharedMemory:/dev/shm'],
  '/usr/bin/env',
  '-i',
  'HOME=$debianHome',
  'USER=root',
  'LOGNAME=root',
  // The Terminal shows plain text: ask programs for no colors or cursor
  // movement.
  'TERM=dumb',
  'LANG=C.UTF-8',
  'TMPDIR=/tmp',
  'PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin',
  if (runtimeFolder != null) ...waylandEnvironment,
  ...command,
];

/// Debian, run under PRoot from the folder Otter installed it in.
class ProotRuntime implements LinuxRuntime {
  ProotRuntime({
    required this.binary,
    required this.root,
    required this.tmp,
    this.fakeProc,
    this.runtimeFolder,
    this.sharedMemory,
    ProcessStarter? start,
  }) : _start = start ?? startProcess;

  final ProotBinary binary;

  /// The Linux root folder on the host.
  final String root;

  /// A folder of Otter's own for PRoot's files.
  final String tmp;

  /// Where the `/proc` stand-ins are written, when [binary] wants them.
  final String? fakeProc;

  /// The host folder that is Debian's [debianRuntimeFolder], if programs
  /// get one.
  final String? runtimeFolder;

  /// The host folder that is Debian's `/dev/shm`, if programs get one.
  final String? sharedMemory;
  final ProcessStarter _start;

  @override
  RuntimeKind get kind => RuntimeKind.debian;

  @override
  String get name => 'Debian';

  @override
  String? get unavailable =>
      Directory(root).existsSync() ? null : runtimeL10n().terminalDebianMissing;

  @override
  Future<String> home() async => debianHome;

  @override
  Future<String?> resolveFolder(String from, String path) async {
    final guest = normalizeGuest(
      path.isEmpty
          ? debianHome
          : path.startsWith('/')
          ? path
          : '$from/$path',
    );
    final paths = GuestPaths(root);
    try {
      final parts = paths.resolve(guest);
      if (parts == null) return null;
      if (!FileSystemEntity.isDirectorySync(paths.host(parts))) return null;
      // The folder as typed, so the Terminal shows the path the person
      // knows rather than where its links lead.
      return guest;
    } on FileSystemException {
      return null;
    }
  }

  @override
  RuntimeRun run(String command, {required String folder}) {
    Directory(tmp).createSync(recursive: true);
    // PRoot leaves out a binding whose folder is missing, and says so.
    for (final folder in [runtimeFolder, sharedMemory].nonNulls) {
      Directory(folder).createSync(recursive: true);
    }
    return ProcessRun(
      _start(
        binary.executable,
        prootArguments(
          root: root,
          folder: folder,
          command: ['/bin/sh', '-c', command],
          linkToSymlink: binary.linkToSymlink,
          binds: prootBinds(binary, fakeProc),
          runtimeFolder: runtimeFolder,
          sharedMemory: sharedMemory,
        ),
        environment: binary.environment(tmp),
      ),
      windows: false,
    );
  }
}

/// The extra bindings [binary] needs: the `/proc` stand-ins under [folder]
/// where the device hides the real files.
List<(String, String)> prootBinds(ProotBinary binary, String? folder) =>
    binary.fakeProc && folder != null ? writeFakeProc(folder) : const [];
