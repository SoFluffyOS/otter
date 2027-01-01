// Debian runs on Android and Linux, and Windows has no such sockets.
@TestOn('!windows')
library;

import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

void main() {
  late Directory dir;
  late DBusServer bus;
  late DBusAddress address;
  late LinuxScreenSaver saver;

  setUp(() async {
    // A short path: a socket's can't be long.
    dir = Directory('/tmp').createTempSync('ob');
    bus = DBusServer();
    address = await bus.listenAddress(
      DBusAddress.unix(path: '${dir.path}/bus'),
    );
    saver = LinuxScreenSaver();
    await saver.connect('${dir.path}/bus');
  });

  tearDown(() async {
    await saver.dispose();
    await bus.close();
    dir.deleteSync(recursive: true);
  });

  DBusClient program() {
    final client = DBusClient(address, authClient: DBusAuthClient(uid: '0'));
    addTearDown(client.close);
    return client;
  }

  Future<List<DBusValue>> call(
    DBusClient client,
    String method,
    List<DBusValue> values, {
    String path = '/org/freedesktop/ScreenSaver',
  }) async => (await client.callMethod(
    destination: 'org.freedesktop.ScreenSaver',
    path: DBusObjectPath(path),
    interface: 'org.freedesktop.ScreenSaver',
    name: method,
    values: values,
  )).returnValues;

  const why = [DBusString('vlc'), DBusString('Playing a video')];

  test('a program asks for the screen, and takes it back', () async {
    final player = program(), other = program();
    final first = (await call(player, 'Inhibit', why)).single;
    final second = (await call(
      player,
      'Inhibit',
      why,
      path: '/ScreenSaver',
    )).single;
    expect(first, isNot(second));
    expect(saver.held.value, isTrue);
    await call(player, 'UnInhibit', [first]);
    expect(saver.held.value, isTrue, reason: 'it asked twice');
    await call(other, 'UnInhibit', [second]);
    expect(saver.held.value, isTrue, reason: 'it isn\'t the other\'s');
    await call(player, 'UnInhibit', [second]);
    expect(saver.held.value, isFalse);
  });

  test('it ends with the bus', () async {
    await call(program(), 'Inhibit', why);
    await saver.disconnect();
    expect(saver.held.value, isFalse);
  });

  test('a program in a loop is refused in the end', () async {
    final player = program();
    for (var i = 0; i < LinuxScreenSaver.limit; i++) {
      await call(player, 'Inhibit', why);
    }
    await expectLater(
      call(player, 'Inhibit', why),
      throwsA(isA<DBusFailedException>()),
    );
  });

  test('one that quits doesn\'t keep it', () async {
    final player = program(), other = program();
    await call(player, 'Inhibit', why);
    await call(other, 'Inhibit', why);
    // D-Bus tells of each program that leaves, but the bus here only of
    // those with a name.
    saver.left(player.uniqueName);
    expect(saver.held.value, isTrue);
    saver.left(other.uniqueName);
    expect(saver.held.value, isFalse);
  });
}
