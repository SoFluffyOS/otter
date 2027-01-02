import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_runtime/services/proot_runtime.dart';
import 'package:otter_runtime/services/pty_session.dart';

import 'fake_runtime.dart';

void main() {
  test('PRoot runs the command as root in the guest folder', () {
    final arguments = prootArguments(
      root: '/data/otter/linux/debian',
      folder: '/etc',
      command: ['/bin/sh', '-c', 'ls'],
    );
    expect(arguments.take(4), [
      '-0',
      '--link2symlink',
      '--kill-on-exit',
      '--sysvipc',
    ]);
    expect(arguments.sublist(4, 8), [
      '-r',
      '/data/otter/linux/debian',
      '-w',
      '/etc',
    ]);
    expect(arguments, containsAllInOrder(['-b', '/dev', '-b', '/proc']));
    // A clean environment, then the command.
    expect(arguments, containsAllInOrder(['/usr/bin/env', '-i', 'TERM=dumb']));
    expect(arguments.sublist(arguments.length - 3), ['/bin/sh', '-c', 'ls']);
    expect(arguments.any((a) => a.contains('/sdcard')), isFalse);
  });

  test('a runtime folder is Debian\'s /run/user/0, with Wayland set up', () {
    final plain = prootArguments(root: '/r', folder: '/', command: ['true']);
    expect(plain.any((a) => a.startsWith('WAYLAND_DISPLAY=')), isFalse);
    final arguments = prootArguments(
      root: '/r',
      folder: '/',
      command: ['true'],
      runtimeFolder: '/data/otter/linux/run',
    );
    expect(
      arguments,
      containsAllInOrder(['-b', '/data/otter/linux/run:/run/user/0', '-i']),
    );
    expect(
      arguments,
      containsAll([
        'XDG_RUNTIME_DIR=/run/user/0',
        'WAYLAND_DISPLAY=wayland-0',
        'XDG_SESSION_TYPE=wayland',
        'GSK_RENDERER=cairo',
        // X11 programs go through Xwayland, and Swing lays out to its
        // window.
        'DISPLAY=:0',
        '_JAVA_AWT_WM_NONREPARENTING=1',
        // LibreOffice's buttons can't be seen without it.
        'OOO_FORCE_DESKTOP=xfce',
        'PULSE_SERVER=unix:/run/user/0/pulse/native',
        'DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/0/bus',
        'BROWSER=/usr/local/bin/xdg-open',
        'NO_AT_BRIDGE=1',
      ]),
    );
    expect(arguments.last, 'true');
  });

  test('a shared memory folder is Debian\'s /dev/shm, after /dev', () {
    final arguments = prootArguments(
      root: '/r',
      folder: '/',
      command: ['true'],
      sharedMemory: '/data/otter/linux/shm',
    );
    expect(
      arguments,
      containsAllInOrder([
        '-b',
        '/dev',
        '-b',
        '/data/otter/linux/shm:/dev/shm',
      ]),
    );
  });

  test('the loader goes in the environment only when there is one', () {
    expect(const ProotBinary('/lib/libproot.so').environment('/tmp/p'), {
      'PROOT_TMP_DIR': '/tmp/p',
    });
    expect(
      const ProotBinary(
        '/lib/libproot.so',
        loader: '/lib/loader.so',
      ).environment('/tmp/p'),
      {'PROOT_TMP_DIR': '/tmp/p', 'PROOT_LOADER': '/lib/loader.so'},
    );
  });

  group('Debian runtime', () {
    late Directory linux;
    late ProotRuntime runtime;
    final started = <(String, List<String>, Map<String, String>?)>[];

    setUp(() {
      started.clear();
      linux = Directory.systemTemp.createTempSync('otter_linux');
      runtime = ProotRuntime(
        binary: const ProotBinary('/nowhere/libproot.so'),
        root: '${linux.path}/debian',
        tmp: '${linux.path}/tmp',
        runtimeFolder: '${linux.path}/run',
        sharedMemory: '${linux.path}/shm',
        start: (executable, arguments, {workingDirectory, environment}) async {
          started.add((executable, arguments, environment));
          throw const ProcessException('/nowhere/libproot.so', [], 'missing');
        },
      );
    });

    tearDown(() => linux.deleteSync(recursive: true));

    test('says so until Debian is installed', () async {
      expect(runtime.kind, RuntimeKind.debian);
      expect(runtime.unavailable, isNotNull);
      Directory('${linux.path}/debian').createSync();
      expect(runtime.unavailable, isNull);
      expect(await runtime.home(), '/root');
    });

    test(
      'a command goes through PRoot and a failed start is reported',
      () async {
        final run = runtime.run('uname -a', folder: '/root');
        final lines = await run.output.toList();
        expect(await run.exitCode, 127);
        expect(lines.single.error, isTrue);
        final (executable, arguments, environment) = started.single;
        expect(executable, '/nowhere/libproot.so');
        expect(arguments.last, 'uname -a');
        expect(environment, {'PROOT_TMP_DIR': '${linux.path}/tmp'});
        expect(Directory('${linux.path}/tmp').existsSync(), isTrue);
        // PRoot leaves out a binding whose folder is missing.
        expect(Directory('${linux.path}/run').existsSync(), isTrue);
        expect(Directory('${linux.path}/shm').existsSync(), isTrue);
        expect(arguments, contains('${linux.path}/shm:/dev/shm'));
      },
    );

    test('the folders shared at that moment show in Debian', () async {
      final shared = <HostFolder>[];
      final sharing = ProotRuntime(
        binary: const ProotBinary('/nowhere/libproot.so'),
        root: '${linux.path}/debian',
        tmp: '${linux.path}/tmp',
        shared: () => shared,
        start: (executable, arguments, {workingDirectory, environment}) async {
          started.add((executable, arguments, environment));
          throw const ProcessException('/nowhere/libproot.so', [], 'missing');
        },
      );
      final music = Directory('${linux.path}/Music')..createSync();
      final bind = '${music.path}:/root/Shared/Music';
      await sharing.run('true', folder: '/').exitCode;
      expect(started.last.$2, isNot(contains(bind)));
      shared.add(
        HostFolder(
          path: music.path,
          name: 'Music',
          labelOf: () => 'Music',
          icon: const IconData(0),
        ),
      );
      await sharing.run('true', folder: '/').exitCode;
      expect(started.last.$2, containsAllInOrder(['-b', bind, 'true']));
    }, skip: Platform.isWindows ? 'There is no PRoot on Windows' : false);

    test('programs draw on the graphics chip while its server runs', () async {
      var ready = false;
      final chip = ProotRuntime(
        binary: const ProotBinary('/nowhere/libproot.so'),
        root: '${linux.path}/debian',
        tmp: '${linux.path}/tmp',
        graphics: () => ready,
        start: (executable, arguments, {workingDirectory, environment}) async {
          started.add((executable, arguments, environment));
          throw const ProcessException('/nowhere/libproot.so', [], 'missing');
        },
      );
      await chip.run('true', folder: '/').exitCode;
      expect(started.last.$2, isNot(contains('GALLIUM_DRIVER=virpipe')));
      ready = true;
      await chip.run('true', folder: '/').exitCode;
      expect(started.last.$2, contains('GALLIUM_DRIVER=virpipe'));
    });

    test('Chromium goes without its sandbox only where chosen', () async {
      var off = false;
      final debian = ProotRuntime(
        binary: const ProotBinary('/nowhere/libproot.so'),
        root: '${linux.path}/debian',
        tmp: '${linux.path}/tmp',
        sandboxOff: () => off,
        start: (executable, arguments, {workingDirectory, environment}) async {
          started.add((executable, arguments, environment));
          throw const ProcessException('/nowhere/libproot.so', [], 'missing');
        },
      );
      await debian.run('true', folder: '/').exitCode;
      expect(started.last.$2.join(' '), isNot(contains('SANDBOX')));
      off = true;
      await debian.run('true', folder: '/').exitCode;
      expect(started.last.$2, containsAll(sandboxOffEnvironment));
    });

    test('the Terminal is Debian\'s own shell, in color', () async {
      final opened = <PtyCommand>[];
      final terminal = ProotRuntime(
        binary: const ProotBinary('/lib/libproot.so', loader: '/lib/loader.so'),
        root: '${linux.path}/debian',
        tmp: '${linux.path}/tmp',
        runtimeFolder: '${linux.path}/run',
        openTerminal: (command, size) async {
          opened.add(command);
          return FakeSession(size);
        },
      );
      await terminal.open((columns: 80, rows: 24));
      final command = opened.single;
      expect(command.executable, '/lib/libproot.so');
      expect(command.environment['PROOT_LOADER'], '/lib/loader.so');
      expect(command.arguments, containsAllInOrder(['-w', '/root']));
      expect(
        command.arguments,
        containsAll(['TERM=xterm-256color', 'WAYLAND_DISPLAY=wayland-0']),
      );
      expect(command.arguments, isNot(contains('TERM=dumb')));
      expect(command.arguments.sublist(command.arguments.length - 2), [
        '/bin/bash',
        '-l',
      ]);
      expect(Directory('${linux.path}/run').existsSync(), isTrue);
    });
  });
}
