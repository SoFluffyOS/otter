import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'fake_clipboard.dart';
import 'program.dart';

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;
  late FakeClipboard clipboard;
  late Program program;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_clipboard');
    final keymap = File('${dir.path}/keymap.xkb')
      ..writeAsBytesSync([...'xkb_keymap {};'.codeUnits, 0]);
    server = WaylandServer();
    clipboard = FakeClipboard();
    compositor = LinuxCompositor(server, keymap: keymap, clipboard: clipboard);
    program = Program(server);
    openToplevel(program, 'Copying');
    program
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 1, [41])
      ..bind('wl_data_device_manager', 3, 50)
      ..request(50, WlDataDeviceManager.iface, 1, [51, 40]);
  });

  tearDown(() {
    server.close();
    compositor.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps a file open until the server lets it go.
    }
  });

  /// The offers the program was given, newest last, with their types.
  List<(int, List<String>)> offers() {
    final result = <(int, List<String>)>[];
    for (final event in program.events) {
      if (event.objectId == 51 && event.opcode == 0) {
        final [id as int] = decodeArgs(
          WlDataDevice.iface.events[0].args,
          event.body,
          [],
        );
        result.add((id, []));
      } else if (result.isNotEmpty &&
          event.objectId == result.last.$1 &&
          event.opcode == 0) {
        final [type as String] = decodeArgs(
          WlDataOffer.iface.events[0].args,
          event.body,
          [],
        );
        result.last.$2.add(type);
      }
    }
    return result;
  }

  test('a program with the keyboard can paste the device\'s clipboard as '
      'text', () async {
    clipboard.text = 'héllo';
    expect(offers(), isEmpty, reason: 'not before it has the keyboard');
    compositor.windows.single.focus();
    final [(offer, types)] = offers();
    expect(types, contains('text/plain;charset=utf-8'));
    expect(types, contains('UTF8_STRING'));
    expect(program.count(51, 5), 1, reason: 'the selection names it');

    final file = File('${dir.path}/pasted');
    final fd = Fd(file.openSync(mode: FileMode.write));
    program.request(offer, WlDataOffer.iface, 1, [
      'text/plain;charset=utf-8',
      fd,
    ]);
    for (var i = 0; i < 500 && !fd.closed; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(fd.closed, isTrue);
    expect(file.readAsStringSync(), 'héllo');
    expect(program.failed, isFalse);
  });

  test('focus again without a new copy offers nothing new', () {
    final window = compositor.windows.single..focus();
    window.focus();
    expect(offers(), hasLength(1));
  });

  test('a copy that isn\'t text passes between programs, and ends when '
      'its program lets it go', () async {
    compositor.windows.single.focus();
    program
      ..request(50, WlDataDeviceManager.iface, 0, [60])
      ..request(60, WlDataSource.iface, 0, ['image/png'])
      ..request(51, WlDataDevice.iface, 1, [60, 0]);
    final (offer, types) = offers().last;
    expect(types, ['image/png']);

    program.request(offer, WlDataOffer.iface, 1, [
      'image/png',
      Fd(File('${dir.path}/picture').openSync(mode: FileMode.write)),
    ]);
    expect(program.count(60, 1), 1, reason: 'the source is asked to send');

    program.request(60, WlDataSource.iface, 1, []);
    expect(
      offers().last.$2,
      contains('text/plain;charset=utf-8'),
      reason: 'the device\'s clipboard is pasted again',
    );
    expect(program.failed, isFalse);
  });

  test('a new copy cancels the one before', () {
    compositor.windows.single.focus();
    program
      ..request(50, WlDataDeviceManager.iface, 0, [60])
      ..request(60, WlDataSource.iface, 0, ['image/png'])
      ..request(51, WlDataDevice.iface, 1, [60, 0])
      ..request(50, WlDataDeviceManager.iface, 0, [61])
      ..request(61, WlDataSource.iface, 0, ['image/jpeg'])
      ..request(51, WlDataDevice.iface, 1, [61, 1]);
    expect(program.count(60, 2), 1, reason: 'cancelled');
    expect(offers().last.$2, ['image/jpeg']);
  });

  test('something newer on the device\'s clipboard replaces a program\'s '
      'picture', () async {
    final window = compositor.windows.single..focus();
    program
      ..request(50, WlDataDeviceManager.iface, 0, [60])
      ..request(60, WlDataSource.iface, 0, ['image/png'])
      ..request(51, WlDataDevice.iface, 1, [60, 0]);
    await Future<void>.delayed(Duration.zero);
    window.focus();
    await Future<void>.delayed(Duration.zero);
    expect(offers().last.$2, ['image/png'], reason: 'the device has nothing');

    // The keyboard goes to Notes, where something is copied, and back.
    clipboard.copies = 1;
    window.focus();
    await Future<void>.delayed(Duration.zero);
    expect(offers().last.$2, contains('text/plain;charset=utf-8'));
    expect(program.count(60, 2), 1, reason: 'cancelled');
  });

  final noSockets = Platform.isWindows
      ? 'programs send through a Unix socket'
      : false;

  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 500 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done(), isTrue);
  }

  test('a password from a password manager goes there as a secret', () async {
    compositor.windows.single.focus();
    for (final (id, types) in [
      (60, ['text/plain', 'x-kde-passwordManagerHint']),
      (61, ['text/plain']),
    ]) {
      program.received.clear();
      program.request(50, WlDataDeviceManager.iface, 0, [id]);
      for (final type in types) {
        program.request(id, WlDataSource.iface, 0, [type]);
      }
      program.request(51, WlDataDevice.iface, 1, [id, 0]);
      await until(() => program.received.isNotEmpty);
      program.received.single.handle.toFile()
        ..writeStringSync('copy $id')
        ..closeSync();
      await until(() => clipboard.text == 'copy $id');
      expect(clipboard.secret, types.length == 2);
    }
  }, skip: noSockets);

  test('pastes with Ctrl + V, and with Shift in a terminal', () async {
    program.request(40, WlSeat.iface, 1, [42]);
    final window = compositor.windows.single..focus();
    List<Object?> keys() => [
      for (final event in program.events)
        if (event.objectId == 42 && event.opcode == 3)
          ...decodeArgs(
            WlKeyboard.iface.events[3].args,
            event.body,
            [],
          ).sublist(2),
    ];
    await window.paste();
    expect(keys(), [29, 1, 47, 1, 47, 0, 29, 0]);

    program
      ..events.clear()
      ..request(8, XdgToplevel.iface, 3, ['xfce4-terminal']);
    clipboard.copies = 1;
    await window.paste();
    expect(keys(), [29, 1, 42, 1, 47, 1, 47, 0, 42, 0, 29, 0]);
  });

  group('pictures on the device\'s clipboard', () {
    setUp(() => clipboard.hasPictures = true);

    /// The program copies a picture, and is asked for it as PNG: its end to
    /// write it to.
    Future<RandomAccessFile> copy() async {
      program.received.clear();
      program
        ..request(50, WlDataDeviceManager.iface, 0, [60])
        ..request(60, WlDataSource.iface, 0, ['image/bmp'])
        ..request(60, WlDataSource.iface, 0, ['image/png'])
        ..request(51, WlDataDevice.iface, 1, [60, 0]);
      await until(() => program.received.isNotEmpty);
      return program.received.single.handle.toFile();
    }

    test('are pasted in a program that had the keyboard all along', () async {
      compositor.windows.single.focus();
      await Future<void>.delayed(Duration.zero);
      expect(offers().last.$2, contains('UTF8_STRING'));

      // Back from the app the picture was copied in.
      clipboard.copyPicture({
        'image/jpeg': [1],
        'image/png': [2, 3],
      });
      compositor.checkClipboard();
      await Future<void>.delayed(Duration.zero);
      final (offer, types) = offers().last;
      expect(types, ['image/jpeg', 'image/png']);
      final file = File('${dir.path}/pasted');
      final fd = Fd(file.openSync(mode: FileMode.write));
      program.request(offer, WlDataOffer.iface, 1, ['image/png', fd]);
      await until(() => fd.closed);
      expect(file.readAsBytesSync(), [2, 3]);
    });

    test('are what a program copied, and stay when it ends', () async {
      final window = compositor.windows.single..focus();
      (await copy())
        ..writeFromSync([4, 5, 6])
        ..closeSync();
      await until(() => clipboard.picture.isNotEmpty);
      expect(clipboard.picture, {
        'image/png': [4, 5, 6],
      });
      window.focus();
      await Future<void>.delayed(Duration.zero);
      expect(offers().last.$2, ['image/bmp', 'image/png']);
      expect(program.count(60, 2), 0, reason: 'its own copy isn\'t newer');

      program.request(60, WlDataSource.iface, 1, []);
      await Future<void>.delayed(Duration.zero);
      expect(offers().last.$2, ['image/png'], reason: 'the device\'s');
    }, skip: noSockets);

    test('aren\'t replaced by one a program sends too late', () async {
      compositor.windows.single.focus();
      final end = await copy();
      clipboard.copyPicture({
        'image/png': [7],
      });
      end
        ..writeFromSync([4, 5, 6])
        ..closeSync();
      compositor.checkClipboard();
      await until(() => offers().last.$2.length == 1);
      expect(clipboard.picture, {
        'image/png': [7],
      });
    }, skip: noSockets);
  });
}
