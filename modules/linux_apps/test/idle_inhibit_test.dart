import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late WaylandServer server;
  late LinuxCompositor compositor;
  late Program player;

  setUp(() {
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    player = Program(server);
  });

  tearDown(() {
    server.close();
    compositor.dispose();
  });

  testWidgets('the screen stays on while the window of a video shows', (
    t,
  ) async {
    openToplevel(player, 'Video');
    await t.pump();
    final window = compositor.windows.single;
    player.bind('zwp_idle_inhibit_manager_v1', 1, 30);
    expect(compositor.keepsAwake.value, isFalse);
    player.request(30, ZwpIdleInhibitManagerV1.iface, 1, [31, 6]);
    expect(compositor.keepsAwake.value, isTrue);

    window.visible = false;
    expect(compositor.keepsAwake.value, isFalse, reason: 'nobody sees it');
    window.visible = true;
    expect(compositor.keepsAwake.value, isTrue);

    // Paused.
    player.request(31, ZwpIdleInhibitorV1.iface, 0, []);
    expect(compositor.keepsAwake.value, isFalse);

    // Closed during the video.
    player.request(30, ZwpIdleInhibitManagerV1.iface, 1, [32, 6]);
    expect(compositor.keepsAwake.value, isTrue);
    player.request(8, XdgToplevel.iface, 0, []);
    expect(compositor.windows, isEmpty);
    expect(compositor.keepsAwake.value, isFalse);
  });

  testWidgets('a part of a window keeps it on too, once it is in one', (
    t,
  ) async {
    openToplevel(player, 'Browser');
    await t.pump();
    player
      ..bind('wl_subcompositor', 1, 40)
      ..bind('zwp_idle_inhibit_manager_v1', 1, 30)
      ..request(3, WlCompositor.iface, 0, [41])
      ..request(40, WlSubcompositor.iface, 1, [42, 41, 6])
      ..request(30, ZwpIdleInhibitManagerV1.iface, 1, [31, 41]);
    expect(compositor.keepsAwake.value, isTrue);
  });

  testWidgets('a wish without a window counts while any shows', (t) async {
    compositor.asksAwake = true;
    expect(compositor.keepsAwake.value, isFalse);
    openToplevel(player, 'Player');
    await t.pump();
    expect(compositor.keepsAwake.value, isTrue);
    compositor.windows.single.visible = false;
    expect(compositor.keepsAwake.value, isFalse);
    compositor.windows.single.visible = true;
    compositor.asksAwake = false;
    expect(compositor.keepsAwake.value, isFalse);
  });
}
