import 'dart:io';

import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/debian_folders.dart';
import 'package:otter_runtime/services/fake_proc.dart';
import 'package:otter_runtime/services/graphics_server.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/proot_binary.dart';
import 'package:otter_runtime/services/process_run.dart';
import 'package:otter_runtime/services/pty_session.dart';
import 'package:otter_runtime/services/shared_binds.dart';
import 'package:otter_runtime/services/shared_folders.dart';
import 'package:otter_runtime/services/terminal_session.dart';

export 'package:otter_runtime/services/debian_folders.dart';

/// What tells programs with windows to draw them through Otter's Wayland
/// socket in [debianRuntimeFolder], and those that only speak X11 through
/// Xwayland, which Otter runs at display `:0`. Sound goes to the PulseAudio
/// Otter runs beside them, and settings through its session bus.
const waylandEnvironment = [
  'XDG_RUNTIME_DIR=$debianRuntimeFolder',
  'WAYLAND_DISPLAY=wayland-0',
  // Chromium and Electron go by this, and look for X11 without it.
  'XDG_SESSION_TYPE=wayland',
  'DISPLAY=:0',
  'PULSE_SERVER=unix:$debianRuntimeFolder/pulse/native',
  'DBUS_SESSION_BUS_ADDRESS=unix:path=$debianRuntimeFolder/bus',
  // Otter's, which opens links on the device.
  'BROWSER=/usr/local/bin/xdg-open',
  // No screen reader runs in Debian. GTK 3 and 4 would look for one on the
  // bus each time they start, and complain.
  'NO_AT_BRIDGE=1',
  'GTK_A11Y=none',
  'GDK_BACKEND=wayland',
  // Without the graphics chip, GTK 4's default renders through Mesa's
  // software GL, which took 3.7 times the CPU of cairo scrolling a list on a
  // Pixel 7.
  'GSK_RENDERER=cairo',
  // X11 for a Qt whose plugin for Wayland isn't installed.
  'QT_QPA_PLATFORM=wayland;xcb',
  // Qt reads its colors from KDE's file, which Otter writes.
  'QT_QPA_PLATFORMTHEME=kde',
  'KDE_SESSION_VERSION=5',
  'SDL_VIDEODRIVER=wayland',
  'MOZ_ENABLE_WAYLAND=1',
  // Java doesn't know Otter's window manager and would keep Swing windows
  // at their first size: Otter doesn't reparent them.
  '_JAVA_AWT_WM_NONREPARENTING=1',
  // LibreOffice takes a desktop it doesn't know for GNOME, whose icons
  // Debian doesn't install with it. It would use the first others it finds:
  // the ones for dark windows, which can't be seen on a light one.
  'OOO_FORCE_DESKTOP=xfce',
];

/// What turns the sandbox of Chromium off, and of what is built on it:
/// Electron's programs and those that show pages with Qt. They refuse to
/// run as root, as everyone is here, while it's on. Debian's Chromium
/// doesn't take a variable, so a file of Otter's there reads the first one.
const sandboxOffEnvironment = [
  'OTTER_CHROMIUM_NO_SANDBOX=1',
  'ELECTRON_DISABLE_SANDBOX=1',
  'QTWEBENGINE_DISABLE_SANDBOX=1',
];

/// What a command outside a terminal gets: nothing draws its colors or
/// cursor movement, so programs are asked for neither.
const plainEnvironment = {'TERM': 'dumb'};

/// What Debian's shell gets in a Terminal. Before each prompt, bash tells
/// the Terminal which folder it is in, for the window's title.
const debianTerminalEnvironment = {
  ...terminalEnvironment,
  'PROMPT_COMMAND': r'''printf '\033]7;file://%s\033\\' "$PWD"''',
};

/// PRoot's arguments that run [command] in the Linux root at [root], in
/// the guest folder [folder], as root. Only the device's own `/dev`,
/// `/proc` and `/sys` show through, and what [binds] adds. With
/// [runtimeFolder], that host folder is Debian's [debianRuntimeFolder] and
/// programs get the [waylandEnvironment]. With [sharedMemory], that host
/// folder is Debian's `/dev/shm`, which Android doesn't have and programs
/// that share memory by name (`shm_open`, `sem_open`) need. [environment]
/// is added to the clean one every command gets. With [graphics], programs
/// draw on the graphics chip, which needs the `GraphicsServer` running.
/// With [sandboxOff], they get the [sandboxOffEnvironment].
List<String> prootArguments({
  required String root,
  required String folder,
  required List<String> command,
  Map<String, String> environment = plainEnvironment,
  bool linkToSymlink = true,
  List<(String, String)> binds = const [],
  String? runtimeFolder,
  String? sharedMemory,
  bool graphics = false,
  bool sandboxOff = false,
}) => [
  '-0',
  if (linkToSymlink) '--link2symlink',
  '--kill-on-exit',
  // Android's kernel has no System V shared memory, semaphores or messages,
  // and some programs don't start without, such as Audacity. PRoot stands in,
  // for the programs started together.
  '--sysvipc',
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
  for (final MapEntry(:key, :value) in environment.entries) '$key=$value',
  'LANG=C.UTF-8',
  'TMPDIR=/tmp',
  'PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin',
  if (runtimeFolder != null) ...waylandEnvironment,
  if (graphics) ...graphicsEnvironment,
  if (sandboxOff) ...sandboxOffEnvironment,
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
    this.shared,
    this.graphics,
    this.sandboxOff,
    ProcessStarter? start,
    PtyStarter? openTerminal,
  }) : _start = start ?? startProcess,
       _openTerminal = openTerminal ?? PtyTerminalSession.start;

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

  /// The device's folders that show in [debianSharedFolder], asked for each
  /// time something starts.
  final Iterable<HostFolder> Function()? shared;

  /// Whether what starts now can draw on the graphics chip.
  final bool Function()? graphics;

  /// Whether Chromium, and what is built on it, starts without its sandbox
  /// from now on.
  final bool Function()? sandboxOff;
  final ProcessStarter _start;
  final PtyStarter _openTerminal;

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
  Future<TerminalSession> open(TerminalSize size) => _openTerminal((
    executable: binary.executable,
    arguments: _arguments(
      folder: debianHome,
      command: const ['/bin/bash', '-l'],
      environment: debianTerminalEnvironment,
    ),
    // PRoot takes the folder inside Debian itself.
    folder: null,
    environment: binary.environment(tmp),
  ), size);

  @override
  String? pathFor(String hostPath) =>
      debianPath(hostPath, root, shared?.call() ?? const []);

  @override
  String? hostPathFor(String path) => devicePath(path, [
    (root, '/'),
    if (runtimeFolder case final folder?) (folder, debianRuntimeFolder),
    if (sharedMemory case final folder?) (folder, '/dev/shm'),
    ...sharedPaths(shared?.call() ?? const []),
  ]);

  @override
  RuntimeRun run(String command, {required String folder}) => ProcessRun(
    _start(
      binary.executable,
      _arguments(folder: folder, command: ['/bin/sh', '-c', command]),
      environment: binary.environment(tmp),
    ),
    windows: false,
  );

  List<String> _arguments({
    required String folder,
    required List<String> command,
    Map<String, String> environment = plainEnvironment,
  }) {
    Directory(tmp).createSync(recursive: true);
    // PRoot leaves out a binding whose folder is missing, and says so.
    for (final folder in [runtimeFolder, sharedMemory].nonNulls) {
      Directory(folder).createSync(recursive: true);
    }
    return prootArguments(
      root: root,
      folder: folder,
      command: command,
      environment: environment,
      linkToSymlink: binary.linkToSymlink,
      binds: [
        ...prootBinds(binary, fakeProc),
        ...sharedBinds(root, shared?.call() ?? const []),
      ],
      runtimeFolder: runtimeFolder,
      sharedMemory: sharedMemory,
      graphics: graphics?.call() ?? false,
      sandboxOff: sandboxOff?.call() ?? false,
    );
  }
}

/// The extra bindings [binary] needs: the `/proc` stand-ins under [folder]
/// where the device hides the real files.
List<(String, String)> prootBinds(ProotBinary binary, String? folder) =>
    binary.fakeProc && folder != null ? writeFakeProc(folder) : const [];
