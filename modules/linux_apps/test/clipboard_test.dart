import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

class _Clipboard implements SharedClipboard {
  String? text;

  @override
  Future<String?> readText() async => text;

  @override
  Future<void> writeText(String text) async => this.text = text;

  /// Changes when something is copied elsewhere.
  int? copies;

  @override
  Future<Object?> stamp() async => copies;
}

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;
  late _Clipboard clipboard;
  late Program program;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_clipboard');
    final keymap = File('${dir.path}/keymap.xkb')
      ..writeAsBytesSync([...'xkb_keymap {};'.codeUnits, 0]);
    server = WaylandServer();
    clipboard = _Clipboard();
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
}
