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
  late LinuxAppearance appearance;

  setUp(() async {
    // A short path: a socket's can't be long.
    dir = Directory('/tmp').createTempSync('ob');
    bus = DBusServer();
    address = await bus.listenAddress(
      DBusAddress.unix(path: '${dir.path}/bus'),
    );
    appearance = LinuxAppearance(root: dir.path);
  });

  tearDown(() async {
    await appearance.dispose();
    await bus.close();
    dir.deleteSync(recursive: true);
  });

  DBusRemoteObject program() {
    final client = DBusClient(address, authClient: DBusAuthClient(uid: '0'));
    addTearDown(client.close);
    return DBusRemoteObject(
      client,
      name: 'org.freedesktop.portal.Desktop',
      path: DBusObjectPath('/org/freedesktop/portal/desktop'),
    );
  }

  const settings = 'org.freedesktop.portal.Settings';
  const group = DBusString('org.freedesktop.appearance');
  const key = DBusString('color-scheme');

  Future<DBusValue> read(
    DBusRemoteObject desktop, {
    String method = 'ReadOne',
    List<DBusValue> values = const [group, key],
  }) async =>
      (await desktop.callMethod(settings, method, values)).returnValues.single;

  test('a program learns whether Otter is dark, and hears a change', () async {
    await appearance.connect('${dir.path}/bus');
    final desktop = program();
    expect(await read(desktop), const DBusVariant(DBusUint32(0)));
    appearance.dark = true;
    expect(await read(desktop), const DBusVariant(DBusUint32(1)));
    expect(
      await read(desktop, method: 'Read'),
      const DBusVariant(DBusVariant(DBusUint32(1))),
      reason: 'the older call wraps it twice',
    );
    final all = await read(
      desktop,
      method: 'ReadAll',
      values: [
        DBusArray.string(['org.freedesktop.*']),
      ],
    );
    expect(all.asDict()[group]!.asStringVariantDict(), {
      'color-scheme': const DBusUint32(1),
    });
    expect(await desktop.getProperty(settings, 'version'), const DBusUint32(2));

    final change = DBusRemoteObjectSignalStream(
      object: desktop,
      interface: settings,
      name: 'SettingChanged',
    ).first;
    await read(desktop);
    appearance.dark = false;
    expect((await change).values, [
      group,
      key,
      const DBusVariant(DBusUint32(2)),
    ]);
  });

  test('it has nothing else to say', () async {
    await appearance.connect('${dir.path}/bus');
    await expectLater(
      read(program(), values: const [group, DBusString('contrast')]),
      throwsA(
        isA<DBusMethodResponseException>().having(
          (error) => error.errorName,
          'name',
          'org.freedesktop.portal.Error.NotFound',
        ),
      ),
    );
    final other = await read(
      program(),
      method: 'ReadAll',
      values: [
        DBusArray.string(['org.gnome.desktop.interface']),
      ],
    );
    expect(other.asDict(), isEmpty);
  });

  test('Debian\'s own portal keeps its name', () async {
    File(
        '${dir.path}/usr/share/dbus-1/services/'
        'org.freedesktop.portal.Desktop.service',
      )
      ..createSync(recursive: true)
      ..writeAsStringSync('[D-BUS Service]');
    await appearance.connect('${dir.path}/bus');
    await expectLater(
      read(program()),
      throwsA(isA<DBusServiceUnknownException>()),
    );
  });

  test('GTK\'s older programs find it in a file', () {
    final file = File('${dir.path}/etc/gtk-3.0/settings.ini');
    appearance.dark = true;
    expect(file.existsSync(), isFalse, reason: 'there is no Debian yet');
    Directory('${dir.path}/etc').createSync();
    appearance.check();
    expect(
      file.readAsStringSync(),
      contains('gtk-application-prefer-dark-theme=true'),
    );
    appearance.dark = false;
    expect(
      file.readAsStringSync(),
      contains('gtk-application-prefer-dark-theme=false'),
    );

    file.writeAsStringSync('[Settings]\ngtk-font-name=Sans 14\n');
    appearance.dark = true;
    expect(
      file.readAsStringSync(),
      '[Settings]\ngtk-font-name=Sans 14\n',
      reason: 'a person wrote it',
    );
  });
}
