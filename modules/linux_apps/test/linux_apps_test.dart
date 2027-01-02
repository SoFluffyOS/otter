import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  testWidgets('a program\'s window is an Otter window, both ways', (t) async {
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    final apps = LinuxApps(compositor);
    final controller = DesktopController(apps);
    addTearDown(() {
      controller.dispose();
      apps.dispose();
      server.close();
      compositor.dispose();
    });
    apps.attach(controller);
    controller.viewport(const Size(800, 600));

    final program = Program(server);
    openToplevel(program, 'Hello');
    await t.pump();
    final window = controller.windows.single;
    expect(window.app.title, 'Hello');

    // The title follows the program.
    program.request(8, XdgToplevel.iface, 2, ['Hello again']);
    expect(window.app.title, 'Hello again');

    // Closing the Otter window asks the program, which may keep it open.
    await t.pump();
    controller.requestClose(window.id);
    await t.pump();
    expect(program.count(8, 1), 1, reason: 'xdg_toplevel.close');
    expect(controller.windows, hasLength(1), reason: 'the program decides');

    // It closes when the program destroys its toplevel.
    program.request(8, XdgToplevel.iface, 0, []);
    await t.pump();
    expect(controller.windows, isEmpty);

    // A program that closes its window closes the Otter one.
    final second = Program(server);
    openToplevel(second, 'Second');
    await t.pump();
    expect(controller.windows.single.app.title, 'Second');
    final surface = controller.windows.single.surface!;
    expect(surface.title.value, 'Second');
    expect(surface.titled, isTrue, reason: 'in the title bar');
    expect(second.failed, isFalse);
    compositor.windows.last.client.close();
    await t.pump();
    expect(controller.windows, isEmpty);
  });

  testWidgets('a video popped out of a browser stays in front, until the '
      'person lets others cover it', (t) async {
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    final apps = LinuxApps(compositor);
    final controller = DesktopController(apps);
    addTearDown(() {
      controller.dispose();
      apps.dispose();
      server.close();
      compositor.dispose();
    });
    apps.attach(controller);
    controller.viewport(const Size(800, 600));

    final browser = Program(server);
    openToplevel(browser, 'Firefox');
    await t.pump();
    expect(controller.windows.single.onTop, isFalse);
    final video = Program(server);
    // Its name may come after its window.
    openToplevel(video, 'Firefox');
    await t.pump();
    final window = controller.windows.last;
    video.request(8, XdgToplevel.iface, 2, ['Picture-in-Picture']);
    await t.pump();
    expect(window.onTop, isTrue);
    expect(window.bounds.x + window.bounds.width, 800 - 16);
    expect(window.bounds.y + window.bounds.height, 600 - 16);
    controller.activate(controller.windows.first.id);
    expect(controller.windows.last, window);

    controller.keepOnTop(window.id, on: false);
    video.request(8, XdgToplevel.iface, 2, ['Picture-in-Picture']);
    await t.pump();
    expect(window.onTop, isFalse, reason: 'the person has the last word');
  });

  testWidgets('a program nobody sees draws once a second, and goes on when '
      'somebody does', (t) async {
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    final apps = LinuxApps(compositor);
    final controller = DesktopController(apps);
    addTearDown(() {
      controller.dispose();
      apps.dispose();
      server.close();
      compositor.dispose();
    });
    apps.attach(controller);
    controller.viewport(const Size(800, 600));
    final program = Program(server);
    openToplevel(program, 'Moving');
    await t.pump();

    var callback = 100;
    // Asks for the next frame, and says whether it came.
    Future<bool> drawn([Duration? after]) async {
      callback += 1;
      program
        ..request(6, WlSurface.iface, 3, [callback])
        ..request(6, WlSurface.iface, 6, []);
      await t.pump(after);
      await t.pump();
      return program.count(callback, 0) == 1;
    }

    expect(await drawn(), isTrue);
    final window = controller.windows.single.id;
    controller.minimize(window);
    await t.pump();
    expect(await drawn(const Duration(milliseconds: 900)), isFalse);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(program.count(callback, 0), 1, reason: 'a second went by');

    expect(await drawn(), isFalse);
    controller.activate(window);
    await t.pump();
    await t.pump();
    expect(program.count(callback, 0), 1, reason: 'it shows again');
    expect(await drawn(), isTrue);

    // One that ends while it's hidden leaves nothing behind.
    controller.minimize(window);
    await t.pump();
    expect(await drawn(), isFalse);
    program.request(8, XdgToplevel.iface, 0, []);
    await t.pump();
    expect(program.failed, isFalse);
  });

  testWidgets('a program\'s window comes forward for what the person did', (
    t,
  ) async {
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    final apps = LinuxApps(compositor);
    final controller = DesktopController(apps);
    addTearDown(() {
      controller.dispose();
      apps.dispose();
      server.close();
      compositor.dispose();
    });
    apps.attach(controller);
    controller.viewport(const Size(800, 600));
    final chat = Program(server);
    openToplevel(chat, 'Chat');
    await t.pump();
    final window = controller.windows.single;
    controller.minimize(window.id);
    final other = Program(server);
    openToplevel(other, 'Other');
    await t.pump();

    chat.bind('xdg_activation_v1', 1, 20);
    void comeForward(String token) =>
        chat.request(20, XdgActivationV1.iface, 2, [token, 6]);
    comeForward('made up');
    await t.pump();
    expect(window.minimized, isTrue);
    comeForward(compositor.activationToken());
    await t.pump();
    expect(window.minimized, isFalse);
    expect(window.active, isTrue);
    expect(chat.failed, isFalse);
  });

  group('a program that ignores close', () {
    late WaylandServer server;
    late LinuxCompositor compositor;
    late LinuxApps apps;
    late DesktopController controller;
    late Program program;

    setUp(() {
      server = WaylandServer();
      compositor = LinuxCompositor(server);
      apps = LinuxApps(compositor);
      controller = DesktopController(apps);
      apps.attach(controller);
      controller.viewport(const Size(800, 600));
      program = Program(server);
      openToplevel(program, 'Stubborn');
    });

    tearDown(() {
      controller.dispose();
      apps.dispose();
      server.close();
      compositor.dispose();
    });

    testWidgets('is said to be still open, and quits when closed again', (
      t,
    ) async {
      await t.pump();
      final linux = compositor.windows.single;
      controller.requestClose(controller.windows.single.id);
      await t.pump(const Duration(seconds: 1));
      expect(linux.stuck, isFalse, reason: 'it has a moment to answer');
      await t.pump(LinuxApps.patience);
      expect(linux.stuck, isTrue);

      controller.requestClose(controller.windows.single.id);
      await t.pump();
      expect(compositor.windows, isEmpty, reason: 'disconnected');
      expect(controller.windows, isEmpty);
    });

    testWidgets('that asks about unsaved work is asked again, not quit', (
      t,
    ) async {
      await t.pump();
      final linux = compositor.windows.single;
      controller.requestClose(controller.windows.single.id);
      await t.pump();
      // The program opens a dialog.
      program
        ..request(3, WlCompositor.iface, 0, [20])
        ..request(5, XdgWmBase.iface, 2, [21, 20])
        ..request(21, XdgSurface.iface, 1, [22])
        ..request(20, WlSurface.iface, 6, []);
      await t.pump(LinuxApps.patience * 2);
      expect(linux.stuck, isFalse);

      controller.requestClose(
        controller.windows.firstWhere((w) => w.app.title == 'Stubborn').id,
      );
      await t.pump();
      expect(compositor.windows, hasLength(2), reason: 'asked, not quit');
      expect(program.count(8, 1), 2);
      await t.pump(LinuxApps.patience);
    });
  });

  testWidgets('the window says when its program hasn\'t closed', (t) async {
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    addTearDown(() {
      server.close();
      compositor.dispose();
    });
    final program = Program(server);
    openToplevel(program, 'Stubborn');
    final linux = compositor.windows.single;
    Future<void> show(String language) => t.pumpWidget(
      DesktopApp(
        language: language,
        localizationsDelegates: linuxAppsL10nDelegates,
        home: LinuxWindowView(window: linux),
      ),
    );
    await show('en');
    expect(find.textContaining('Stubborn'), findsNothing);
    linux.stuck = true;
    await t.pump();
    expect(
      find.text("Stubborn hasn't closed. Close it again to force it to quit."),
      findsOneWidget,
    );
    await show('vi');
    expect(
      find.text('Stubborn chưa đóng. Đóng thêm lần nữa để buộc thoát.'),
      findsOneWidget,
    );
  });
}
