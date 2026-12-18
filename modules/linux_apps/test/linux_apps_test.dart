import 'package:fluffy_window_manager/fluffy_window_manager.dart';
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

    // Closing the Otter window asks the program to close.
    await t.pump();
    controller.close(window.id);
    await t.pump();
    expect(program.count(8, 1), 1, reason: 'xdg_toplevel.close');

    // A program that closes its window closes the Otter one.
    final second = Program(server);
    openToplevel(second, 'Second');
    await t.pump();
    expect(controller.windows.single.app.title, 'Second');
    expect(second.failed, isFalse);
    compositor.windows.last.client.close();
    await t.pump();
    expect(controller.windows, isEmpty);
  });
}
