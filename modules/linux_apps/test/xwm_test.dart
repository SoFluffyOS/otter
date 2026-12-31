import 'dart:convert';
import 'dart:typed_data';

import 'package:fluffy_window_manager/fluffy_window_manager.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_linux_apps/services/x11/connection.dart';
import 'package:wayland_server/wayland_server.dart';

import 'fake_x_server.dart';
import 'program.dart';

/// Lets the fake X server's replies and events through.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late WaylandServer server;
  late LinuxCompositor compositor;
  late FakeXServer x;
  late Program xwayland;
  late LinuxXwm xwm;
  late _Clipboard clipboard;

  setUp(() async {
    server = WaylandServer();
    clipboard = _Clipboard();
    compositor = LinuxCompositor(server, clipboard: clipboard);
    x = FakeXServer();
    final connection = await X11Connection.connect(x.output, x.receive);
    xwm = await compositor.manageX(connection);
    // Xwayland's Wayland side: the compositor and xwayland_shell_v1.
    xwayland = Program(server)
      ..request(1, WlDisplay.iface, 1, [2])
      ..bind('wl_compositor', 6, 3)
      ..bind('xwayland_shell_v1', 1, 4);
  });

  tearDown(() async {
    await xwm.close();
    await x.close();
    compositor.dispose();
    server.close();
  });

  /// Xwayland makes surface [surface] for an X window and gives it
  /// [serial], effective at its next commit.
  void surfaceFor(int surface, int serial) {
    xwayland
      ..request(3, WlCompositor.iface, 0, [surface])
      ..request(4, XwaylandShellV1.iface, 1, [surface + 1, surface])
      ..request(surface + 1, XwaylandSurfaceV1.iface, 0, [
        serial & 0xffffffff,
        serial >> 32,
      ])
      ..request(surface, WlSurface.iface, 6, []);
  }

  /// A program opens X window [id], titled [title], of class [name].
  Future<LinuxWindow> open(
    int id, {
    String title = 'Calculator',
    String name = 'xcalc',
    int serial = 1,
    int surface = 10,
  }) async {
    x
      ..createNotify(id, x: 0, y: 0, width: 240, height: 320)
      ..setText(id, '_NET_WM_NAME', title, type: 'UTF8_STRING')
      ..setText(id, 'WM_CLASS', '$name\u0000${name.toUpperCase()}\u0000')
      ..mapRequest(id);
    await settle();
    surfaceFor(surface, serial);
    x.surfaceSerial(id, serial);
    await settle();
    return compositor.windows.last;
  }

  testWidgets('an X window that takes keys opens the on-screen keyboard '
      'from its title bar\'s switch, not on a tap', (t) async {
    final window = (await t.runAsync(() => open(0x200001)))!;
    expect(window.textField, LinuxTextField.keys);
    final surface = WindowSurface(const SizedBox());
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: WindowSurfaceScope(
          surface: surface,
          child: LinuxWindowView(window: window),
        ),
      ),
    );
    await t.pump();
    final keyboard = surface.captionButtons.value.single;
    expect(keyboard.label(), 'On-screen keyboard');
    expect(keyboard.selected, isFalse);

    // A calculator's buttons take taps.
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isFalse);

    keyboard.onPressed();
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);
    // Without suggestions, keyboards don't do Vietnamese Telex either.
    expect(
      t.testTextInput.setClientArgs,
      containsPair('enableSuggestions', true),
    );
    expect(t.testTextInput.setClientArgs, containsPair('autocorrect', false));
    expect(
      t.testTextInput.setClientArgs,
      containsPair('enableIMEPersonalizedLearning', false),
    );
    expect(surface.captionButtons.value.single.selected, isTrue);
    // A tap keeps it, and brings it back when put away.
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);

    surface.captionButtons.value.single.onPressed();
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isFalse);
    expect(surface.captionButtons.value.single.selected, isFalse);

    await t.pumpWidget(const SizedBox());
    expect(surface.captionButtons.value, isEmpty);
  });

  test('the window manager takes over the X screen', () {
    expect(compositor.xwm, xwm);
    final supported =
        x.properties[(FakeXServer.root, x.atom('_NET_SUPPORTED'))];
    expect(supported, isNotNull);
    expect(
      x.properties[(FakeXServer.root, x.atom('_NET_SUPPORTING_WM_CHECK'))],
      isNotNull,
    );
    expect(xwayland.failed, isFalse);
  });

  test(
    'a mapped X window shows as a window, with its title and class',
    () async {
      final window = await open(0x200001);
      expect(compositor.windows, hasLength(1));
      expect(window.isX, isTrue);
      expect(window.title, 'Calculator');
      // X can't say where text goes: a tap opens the keyboard, focused or
      // not.
      expect(window.textField, LinuxTextField.keys);
      window.focus();
      expect(window.textField, LinuxTextField.keys);
      expect(window.appId, 'XCALC');
      expect(x.mapped, contains(0x200001));
      // WM_STATE says it's showing.
      expect(x.properties[(0x200001, x.atom('WM_STATE'))]!.$3.first, 1);
    },
  );

  test('the serial may come before the surface commits', () async {
    x
      ..createNotify(0x200001)
      ..mapRequest(0x200001)
      ..surfaceSerial(0x200001, 7);
    await settle();
    expect(compositor.windows, isEmpty);
    surfaceFor(10, 7);
    await settle();
    expect(compositor.windows, hasLength(1));
  });

  test('a new title shows', () async {
    final window = await open(0x200001);
    x
      ..setText(0x200001, '_NET_WM_NAME', 'Sum', type: 'UTF8_STRING')
      ..propertyNotify(0x200001, '_NET_WM_NAME');
    await settle();
    expect(window.title, 'Sum');
  });

  test(
    'a program\'s own title bar and edges move and size its window',
    () async {
      final window = await open(0x200001);
      final asked = <LinuxWindowRequest>[];
      window.onRequest = asked.add;
      Future<void> ask(int direction) async {
        x.clientMessage(0x200001, x.atom('_NET_WM_MOVERESIZE'), [
          40,
          10,
          direction,
          1,
          1,
        ]);
        await settle();
      }

      await ask(8);
      expect(asked.single, isA<LinuxWindowMove>());
      asked.clear();
      for (var edge = 0; edge < 8; edge++) {
        await ask(edge);
      }
      expect(
        [
          for (final r in asked.cast<LinuxWindowResize>())
            (r.horizontal, r.vertical),
        ],
        [(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)],
      );
      asked.clear();
      // By keyboard, and stop.
      await ask(10);
      await ask(11);
      expect(asked, isEmpty);
      // Programs ask only a window manager that says it can.
      final (_, _, supported) =
          x.properties[(FakeXServer.root, x.atom('_NET_SUPPORTED'))]!;
      expect(
        supported.buffer.asUint32List(supported.offsetInBytes),
        contains(x.atom('_NET_WM_MOVERESIZE')),
      );
    },
  );

  test('closing asks the program when it understands WM_DELETE_WINDOW, '
      'and kills it when not', () async {
    x.setCards(0x200001, 'WM_PROTOCOLS', 'ATOM', [x.atom('WM_DELETE_WINDOW')]);
    final polite = await open(0x200001);
    polite.close();
    await settle();
    expect(x.sent.single.$1, 0x200001);
    expect(x.sent.single.$3.first, x.atom('WM_DELETE_WINDOW'));
    expect(x.killed, isEmpty);

    final rude = await open(0x200002, serial: 2, surface: 20);
    rude.close();
    await settle();
    expect(x.killed, [0x200002]);
  });

  test('unmapping or destroying the X window closes its window', () async {
    await open(0x200001);
    x.unmapNotify(0x200001);
    await settle();
    expect(compositor.windows, isEmpty);
    expect(x.properties[(0x200001, x.atom('WM_STATE'))]!.$3.first, 0);

    await open(0x200002, serial: 2, surface: 20);
    x.destroyNotify(0x200002);
    await settle();
    expect(compositor.windows, isEmpty);
  });

  test(
    'a window follows its Otter window, and comes forward when chosen',
    () async {
      final window = await open(0x200001);
      window.moveTo(300, 120);
      await settle();
      expect(x.geometry[0x200001]!.x, 300);
      expect(x.geometry[0x200001]!.y, 120);

      window
        ..activated = true
        ..resize(400, 300);
      await settle();
      expect(x.geometry[0x200001]!.width, 400);
      expect(
        x.properties[(FakeXServer.root, x.atom('_NET_ACTIVE_WINDOW'))]!.$3,
        [1, 0, 32, 0],
      );
    },
  );

  test('a window keeps its Otter window\'s size when its program asks '
      'for another, and is told so', () async {
    final window = await open(0x200001)
      ..resize(400, 300);
    await settle();
    x.configureRequest(0x200001, width: 120, height: 80);
    await settle();
    expect(x.geometry[0x200001]!.width, 400);
    expect(x.geometry[0x200001]!.height, 300);
    final (to, told) = x.sentEvents.last;
    expect(to, 0x200001);
    expect(told.getUint8(0), 22, reason: 'a synthetic ConfigureNotify');
    expect(told.getUint16(20, Endian.little), 400);
    expect(window.closed, isFalse);
  });

  test(
    'a menu shows as a popup over the window, where the program put it',
    () async {
      final window = await open(0x200001);
      window.moveTo(300, 120);
      await settle();
      x
        ..createNotify(0x200005, x: 340, y: 150, overrideRedirect: true)
        ..mapNotify(0x200005, overrideRedirect: true);
      await settle();
      surfaceFor(30, 9);
      x.surfaceSerial(0x200005, 9);
      await settle();
      expect(compositor.windows, hasLength(1));
      final popup = window.popups.single;
      expect(popup.x, 40);
      expect(popup.y, 30);

      x.unmapNotify(0x200005);
      await settle();
      expect(window.popups, isEmpty);
    },
  );

  test('a transient window opens over its owner', () async {
    final owner = await open(0x200001);
    x.setCards(0x200002, 'WM_TRANSIENT_FOR', 'WINDOW', [0x200001]);
    final dialog = await open(0x200002, title: 'Error', serial: 2, surface: 20);
    expect(dialog.parent, owner);
  });

  test('a finger is the pointer in X windows, though Xwayland takes '
      'touches', () async {
    final window = await open(0x200001);
    xwayland
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 2, [41]);
    expect(window.takesTouch, isFalse);
    expect(xwayland.failed, isFalse);
  });

  test('a program that takes no keys gets no keyboard, and no focus', () async {
    x.setCards(0x200001, 'WM_HINTS', 'WM_HINTS', [1, 0, 0, 0, 0, 0, 0, 0, 0]);
    final window = await open(0x200001, title: 'xeyes', name: 'xeyes');
    expect(window.textField, isNull);
    window.focus();
    await settle();
    const setInputFocus = 42;
    expect(x.requests.where((r) => r.$1 == setInputFocus), isEmpty);

    // It may change its mind.
    x
      ..setCards(0x200001, 'WM_HINTS', 'WM_HINTS', [1, 1, 0, 0, 0, 0, 0, 0, 0])
      ..propertyNotify(0x200001, 'WM_HINTS');
    await settle();
    expect(window.textField, LinuxTextField.keys);
    window.focus();
    await settle();
    expect(x.requests.where((r) => r.$1 == setInputFocus), hasLength(1));
  });

  test('size hints of one size make a fixed size', () async {
    x.setCards(0x200001, 'WM_NORMAL_HINTS', 'WM_SIZE_HINTS', [
      16 | 32,
      0,
      0,
      0,
      0,
      200,
      150,
      200,
      150,
    ]);
    final window = await open(0x200001);
    expect(window.fixedSize, (width: 200, height: 150));
  });

  test('xdg_output gives the screen in points, which Xwayland uses', () {
    compositor.screen = (width: 900, height: 600);
    xwayland
      ..bind('wl_output', 4, 50)
      ..bind('zxdg_output_manager_v1', 3, 51)
      ..request(51, ZxdgOutputManagerV1.iface, 1, [52, 50]);
    final sizes = [
      for (final event in xwayland.events)
        if (event.objectId == 52 && event.opcode == 1)
          decodeArgs(ZxdgOutputV1.iface.events[1].args, event.body, []),
    ];
    expect(sizes.last, [900, 600]);

    compositor.screen = (width: 1000, height: 640);
    final again = [
      for (final event in xwayland.events)
        if (event.objectId == 52 && event.opcode == 1)
          decodeArgs(ZxdgOutputV1.iface.events[1].args, event.body, []),
    ];
    expect(again.last, [1000, 640]);
    expect(xwayland.failed, isFalse);
  });

  test('text an X program copies goes on the device\'s clipboard', () async {
    x.selectionOwner(0x100, 0x200001, 'CLIPBOARD');
    await settle();
    final (wm, selection, target, property) = x.conversions.single;
    expect(selection, x.atom('CLIPBOARD'));
    expect(target, x.atom('UTF8_STRING'));
    // The program answers in the window manager's property.
    x
      ..setText(wm, '_OTTER_SELECTION', 'Xin chào, Otter', type: 'UTF8_STRING')
      ..selectionNotify(wm, 'CLIPBOARD', target, property);
    await settle();
    expect(clipboard.text, 'Xin chào, Otter');
    expect(x.properties[(wm, property)], isNull, reason: 'read and deleted');

    // The window manager's own taking of the clipboard isn't a copy.
    x.selectionOwner(0x100, wm, 'CLIPBOARD');
    await settle();
    expect(x.conversions, hasLength(1));
  });

  test('X programs paste the device\'s clipboard', () async {
    clipboard.text = 'Xin chào → Otter';
    final window = await open(0x200001)
      ..focus();
    await settle();
    final wm = x.owners[x.atom('CLIPBOARD')]!;

    (int, ByteData) answer() => x.sentEvents.last;
    int answered() => answer().$2.getUint32(20, Endian.little);

    x.selectionRequest(wm, 0x200001, 'CLIPBOARD', 'TARGETS', 'P');
    await settle();
    expect(answer().$1, 0x200001);
    expect(answered(), x.atom('P'));
    final targets = x.properties[(0x200001, x.atom('P'))]!.$3;
    expect(
      ByteData.sublistView(targets).getUint32(4, Endian.little),
      x.atom('UTF8_STRING'),
    );

    x.selectionRequest(wm, 0x200001, 'CLIPBOARD', 'UTF8_STRING', 'P');
    await settle();
    expect(
      utf8.decode(x.properties[(0x200001, x.atom('P'))]!.$3),
      'Xin chào → Otter',
    );

    // Latin-1 has à but not the arrow.
    x.selectionRequest(wm, 0x200001, 'CLIPBOARD', 'STRING', 'P');
    await settle();
    expect(
      latin1.decode(x.properties[(0x200001, x.atom('P'))]!.$3),
      'Xin chào ? Otter',
    );

    x.selectionRequest(wm, 0x200001, 'CLIPBOARD', 'image/png', 'P');
    await settle();
    expect(answered(), 0, reason: 'refused');
    expect(window.closed, isFalse);
  });
}

class _Clipboard implements SharedClipboard {
  String? text;

  @override
  Future<String?> readText() async => text;

  @override
  Future<void> writeText(String text) async => this.text = text;
}
