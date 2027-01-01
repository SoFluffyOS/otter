import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late WaylandServer server;
  late LinuxCompositor compositor;
  late Program mail, browser;
  late LinuxWindow mailWindow, browserWindow;
  final asked = <LinuxWindowRequest>[];

  setUp(() {
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    mail = Program(server);
    openToplevel(mail, 'Mail');
    browser = Program(server);
    openToplevel(browser, 'Browser');
    for (final program in [mail, browser]) {
      program.bind('xdg_activation_v1', 1, 20);
    }
    asked.clear();
    mailWindow = compositor.windows.first;
    browserWindow = compositor.windows.last..onRequest = asked.add;
  });

  tearDown(() {
    server.close();
    compositor.dispose();
  });

  /// Has [program] ask for a token, with [id] for the object.
  String tokenFor(Program program, int id) {
    program
      ..request(20, XdgActivationV1.iface, 1, [id])
      ..request(id, XdgActivationTokenV1.iface, 3, []);
    final done = program.events.lastWhere((e) => e.objectId == id);
    return decodeArgs(
          XdgActivationTokenV1.iface.events[0].args,
          done.body,
          [],
        ).single!
        as String;
  }

  void comeForward(String token) =>
      browser.request(20, XdgActivationV1.iface, 2, [token, 6]);

  test('a program the person is in can have another come forward, once', () {
    mailWindow.focus();
    final token = tokenFor(mail, 21);
    comeForward(token);
    expect(asked, [isA<LinuxWindowActivate>()]);
    comeForward(token);
    expect(asked, hasLength(1));
    expect(browser.failed, isFalse);
  });

  test('a program can\'t come forward by itself', () {
    comeForward('made up');
    comeForward(tokenFor(browser, 21));
    mailWindow.focus();
    comeForward(tokenFor(browser, 22));
    // The person is in something of Otter's.
    browserWindow.focus();
    browserWindow.letGo();
    comeForward(tokenFor(browser, 23));
    expect(asked, isEmpty);
    expect(browser.failed, isFalse, reason: 'it gets a token all the same');
  });

  test('a token is asked for once', () {
    tokenFor(mail, 21);
    mail.request(21, XdgActivationTokenV1.iface, 3, []);
    expect(mail.failed, isTrue);
  });

  testWidgets('a program that asks for its own token after a notification '
      'comes forward', (t) async {
    mailWindow.focus();
    compositor.activationToken();
    comeForward(tokenFor(browser, 21));
    expect(asked, hasLength(1));
    comeForward(tokenFor(browser, 22));
    expect(asked, hasLength(1), reason: 'once');

    compositor.activationToken();
    await t.pump(const Duration(seconds: 6));
    comeForward(tokenFor(browser, 23));
    expect(asked, hasLength(1), reason: 'too late');

    // One that knew what to do with the token.
    comeForward(compositor.activationToken());
    expect(asked, hasLength(2));
    comeForward(tokenFor(browser, 24));
    expect(asked, hasLength(2));
    await t.pump(const Duration(seconds: 31));
  });

  testWidgets('a token runs out', (t) async {
    final late = compositor.activationToken();
    await t.pump(const Duration(seconds: 31));
    comeForward(late);
    expect(asked, isEmpty);
    comeForward(compositor.activationToken());
    expect(asked, hasLength(1));
    await t.pumpWidget(const SizedBox());
  });
}
