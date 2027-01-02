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
  late LinuxNotifications notifications;
  late DBusClient program;
  late DBusRemoteObject desktop;
  final shown = <LinuxNotice>[], gone = <int>[], heard = <String>[];

  setUp(() async {
    // A short path: a socket's can't be long.
    dir = Directory('/tmp').createTempSync('ob');
    bus = DBusServer();
    final address = await bus.listenAddress(
      DBusAddress.unix(path: '${dir.path}/bus'),
    );
    shown.clear();
    gone.clear();
    heard.clear();
    notifications = LinuxNotifications()
      ..onShow = shown.add
      ..onGone = gone.add;
    await notifications.connect('${dir.path}/bus');
    program = DBusClient(address, authClient: DBusAuthClient(uid: '0'));
    desktop = DBusRemoteObject(
      program,
      name: 'org.freedesktop.Notifications',
      path: DBusObjectPath('/org/freedesktop/Notifications'),
    );
    // One stream for all, so they're heard in order.
    DBusSignalStream(
      program,
      interface: 'org.freedesktop.Notifications',
    ).listen((event) {
      heard.add(
        '${event.name} ${event.values.map((v) => v.toNative()).join(' ')}',
      );
    });
  });

  tearDown(() async {
    await notifications.dispose();
    await program.close();
    await bus.close();
    dir.deleteSync(recursive: true);
  });

  Future<int> notify(
    String title, {
    int replaces = 0,
    List<String> actions = const [],
    Map<String, DBusValue> hints = const {},
  }) async {
    final response = await desktop.callMethod(
      'org.freedesktop.Notifications',
      'Notify',
      [
        const DBusString('Mail'),
        DBusUint32(replaces),
        const DBusString(''),
        DBusString(title),
        const DBusString('See you at 8'),
        DBusArray.string(actions),
        DBusDict.stringVariant(hints),
        const DBusInt32(-1),
      ],
      replySignature: DBusSignature('u'),
    );
    return response.returnValues.single.asUint32();
  }

  /// Lets signals come through the socket.
  Future<void> settle() async {
    await program.ping('org.freedesktop.DBus');
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  test('a program may come forward for what the person did', () async {
    notifications.activationToken = () => 'token';
    final id = await notify('Lan', actions: ['default', 'Open']);
    notifications
      ..act(id, 'unknown')
      ..opened(id);
    await settle();
    expect(heard, ['ActivationToken $id token', 'ActionInvoked $id default']);
  });

  test('a program\'s notification shows, with its buttons', () async {
    final id = await notify(
      'Lan',
      actions: ['default', 'Open', 'archive', 'Archive'],
      hints: {
        'desktop-entry': const DBusString('org.example.Mail'),
        'value': const DBusInt32(140),
      },
    );
    final notice = shown.single;
    expect(notice.id, id);
    expect(notice.program, 'Mail');
    expect(notice.entry, 'org.example.Mail');
    expect((notice.title, notice.body), ('Lan', 'See you at 8'));
    expect(notice.actions, [('archive', 'Archive')]);
    expect(notice.progress, 100);

    // A text too long to show ends between two letters.
    final start = 'a' * (LinuxNotifications.longest - 2);
    await notify('$start🦦 and more');
    expect(shown.last.title, '$start…');

    // Changed, it stays the same one.
    expect(await notify('Lan (2)', replaces: id, actions: ['a', 'A']), id);
    expect(shown.last.title, 'Lan (2)');
    notifications.act(id, 'archive');
    await settle();
    expect(heard, isEmpty, reason: 'it has that button no more');
  });

  test('the program hears what the person does with it', () async {
    final id = await notify('a', actions: ['default', '', 'x', 'X']);
    await settle();
    notifications
      ..act(id, 'x')
      ..opened(id)
      ..dismissed(id)
      ..dismissed(id);
    await settle();
    expect(heard, [
      'ActionInvoked $id x',
      'ActionInvoked $id default',
      'NotificationClosed $id 2',
    ]);
    expect(gone, isEmpty);

    // One without anything to open.
    heard.clear();
    final plain = await notify('b');
    notifications.opened(plain);
    await settle();
    expect(heard, isEmpty);
  });

  test('a chat program hears an answer', () async {
    final info = await desktop.callMethod(
      'org.freedesktop.Notifications',
      'GetCapabilities',
      const [],
    );
    expect(info.returnValues.single.asStringArray(), contains('inline-reply'));
    final id = await notify('Lan', actions: ['inline-reply', 'Reply']);
    expect(shown.single.reply, 'Reply');
    expect(shown.single.actions, isEmpty, reason: 'not a button too');
    await notifications.reply(id, 'On my way');
    await settle();
    expect(heard, ['NotificationReplied $id On my way']);

    // One that takes none, and one that is gone.
    final plain = await notify('b');
    expect(shown.last.reply, isNull);
    await expectLater(notifications.reply(plain, 'a'), throwsStateError);
    notifications.dismissed(id);
    await expectLater(notifications.reply(id, 'a'), throwsStateError);
  });

  test('the program takes it back', () async {
    final id = await notify('a');
    await desktop.callMethod(
      'org.freedesktop.Notifications',
      'CloseNotification',
      [DBusUint32(id)],
    );
    await settle();
    expect(gone, [id]);
    expect(heard, ['NotificationClosed $id 3']);
  });

  test('a program in a loop can\'t fill the panel', () async {
    for (var i = 0; i < LinuxNotifications.limit; i++) {
      await notify('$i');
    }
    expect(gone, isEmpty);
    await notify('one more');
    expect(gone, [shown.first.id]);
  });
}
