// Debian runs on Android and Linux, and Windows has no such sockets.
@TestOn('!windows')
library;

import 'dart:io';
import 'dart:ui';

import 'package:dbus/dbus.dart';
import 'package:fluffy_desktop/fluffy_desktop.dart';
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

  void follow({required bool dark, DesktopAccent accent = .blue}) =>
      appearance.follow(dark: dark, accent: accent);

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
    follow(dark: true);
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
      'accent-color': isA<DBusStruct>(),
    });
    expect(await desktop.getProperty(settings, 'version'), const DBusUint32(2));

    final change = DBusRemoteObjectSignalStream(
      object: desktop,
      interface: settings,
      name: 'SettingChanged',
    ).first;
    await read(desktop);
    follow(dark: false);
    expect((await change).values, [
      group,
      key,
      const DBusVariant(DBusUint32(2)),
    ]);
  });

  test('a program learns the accent color, and hears a change', () async {
    await appearance.connect('${dir.path}/bus');
    final desktop = program();
    const accent = DBusString('accent-color');
    Future<List<double>> color() async => [
      for (final part in (await read(
        desktop,
        values: const [group, accent],
      )).asVariant().asStruct())
        part.asDouble(),
    ];
    expect(await color(), [-1, -1, -1], reason: 'not known yet');
    follow(dark: true);
    expect(await color(), [
      for (final part in [0x65, 0xae, 0xff]) closeTo(part / 255, .001),
    ]);

    final changes = <DBusSignal>[];
    final signals = DBusRemoteObjectSignalStream(
      object: desktop,
      interface: settings,
      name: 'SettingChanged',
    ).listen(changes.add);
    addTearDown(signals.cancel);
    await read(desktop);
    follow(dark: true, accent: .green);
    follow(dark: true, accent: .green);
    await read(desktop);
    expect(
      changes.single.values[1],
      accent,
      reason: 'it is as dark as before, and told once',
    );
    expect(
      changes.single.values[2].asVariant().asStruct().first.asDouble(),
      closeTo(0x86 / 255, .001),
    );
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

  test('Debian\'s own portal keeps its name, and asks Otter', () async {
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

    const backend = 'org.freedesktop.impl.portal.Settings';
    const name = 'org.freedesktop.impl.portal.desktop.otter';
    Directory('${dir.path}/etc').createSync();
    follow(dark: true);
    final client = DBusClient(address, authClient: DBusAuthClient(uid: '0'));
    addTearDown(client.close);
    final otter = DBusRemoteObject(
      client,
      name: name,
      path: DBusObjectPath('/org/freedesktop/portal/desktop'),
    );
    final answer = await otter.callMethod(backend, 'Read', const [group, key]);
    expect(
      answer.returnValues.single,
      const DBusVariant(DBusUint32(1)),
      reason: 'the portal wraps it again for the program',
    );
    final change = DBusRemoteObjectSignalStream(
      object: otter,
      interface: backend,
      name: 'SettingChanged',
    ).first;
    await otter.getProperty(backend, 'version');
    follow(dark: false);
    expect((await change).values, [
      group,
      key,
      const DBusVariant(DBusUint32(2)),
    ]);

    String file(String path) => File('${dir.path}/$path').readAsStringSync();
    expect(
      file('usr/local/share/xdg-desktop-portal/portals/otter.portal'),
      allOf(contains('DBusName=$name\n'), contains('Interfaces=$backend\n')),
    );
    expect(
      file('etc/xdg/xdg-desktop-portal/portals.conf'),
      contains('$backend=otter;gtk\n'),
      reason: 'the rest stays with GTK\'s',
    );
  });

  test('GTK\'s older programs find it in a file', () {
    final file = File('${dir.path}/etc/gtk-3.0/settings.ini');
    follow(dark: true);
    expect(file.existsSync(), isFalse, reason: 'there is no Debian yet');
    Directory('${dir.path}/etc').createSync();
    appearance.check();
    expect(
      file.readAsStringSync(),
      contains('gtk-application-prefer-dark-theme=true'),
    );
    follow(dark: false);
    expect(
      file.readAsStringSync(),
      contains('gtk-application-prefer-dark-theme=false'),
    );

    file.writeAsStringSync('[Settings]\ngtk-font-name=Sans 14\n');
    follow(dark: true);
    expect(
      file.readAsStringSync(),
      '[Settings]\ngtk-font-name=Sans 14\n',
      reason: 'a person wrote it',
    );
  });

  test('Qt\'s programs find its colors in KDE\'s file', () {
    Directory('${dir.path}/etc').createSync();
    final file = File('${dir.path}/etc/xdg/kdeglobals');

    Color color(String group, String key) {
      final text = file.readAsStringSync().split('[Colors:$group]')[1];
      final [r, g, b] = RegExp('$key=(.*)')
          .firstMatch(text)![1]!
          .split(',')
          .map(int.parse)
          .toList();
      return Color.fromARGB(255, r, g, b);
    }

    double contrast(Color a, Color b) {
      final [low, high] = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (high + .05) / (low + .05);
    }

    for (final dark in [true, false]) {
      for (final accent in DesktopAccent.values) {
        follow(dark: dark, accent: accent);
        for (final group in ['Window', 'View', 'Button', 'Tooltip', 'Header']) {
          final behind = color(group, 'BackgroundNormal');
          expect(
            behind.computeLuminance(),
            dark ? lessThan(.06) : greaterThan(.7),
          );
          for (final on in ['Normal', 'Inactive', 'Link', 'Negative']) {
            expect(
              contrast(color(group, 'Foreground$on'), behind),
              greaterThan(4),
              reason: '$on on $group can be read, with ${accent.name}',
            );
          }
        }
        final selected = color('Selection', 'BackgroundNormal');
        expect(selected, accent.color(dark));
        expect(
          contrast(color('Selection', 'ForegroundNormal'), selected),
          greaterThan(4.5),
          reason: 'what is selected can be read, with ${accent.name}',
        );
      }
    }
    // KDE's own programs switch between two files of theirs instead.
    follow(dark: true, accent: .green);
    final globals = file.readAsStringSync();
    for (final (name, accent) in [
      ('Dark', DesktopAccent.green.dark),
      ('Light', DesktopAccent.green.light),
    ]) {
      final scheme = File(
        '${dir.path}/usr/local/share/color-schemes/Breeze$name.colors',
      ).readAsStringSync();
      expect(scheme, contains('Name=Otter $name\n'));
      file.writeAsStringSync(scheme);
      expect(color('Selection', 'BackgroundNormal'), accent);
      expect(
        color('Window', 'BackgroundNormal').computeLuminance(),
        name == 'Dark' ? lessThan(.06) : greaterThan(.7),
      );
    }
    file.writeAsStringSync(globals);
    // Or else one click opens a file in Qt's file window.
    expect(file.readAsStringSync(), contains('SingleClick=false'));

    file.writeAsStringSync('[General]\n');
    follow(dark: true);
    expect(file.readAsStringSync(), '[General]\n', reason: 'a person\'s own');
  });
}
