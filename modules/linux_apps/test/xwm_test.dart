import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fluffy_window_manager/fluffy_window_manager.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_linux_apps/services/x11/connection.dart';
import 'package:wayland_server/wayland_server.dart';

import 'fake_clipboard.dart';
import 'fake_x_server.dart';
import 'program.dart';

/// Lets the fake X server's replies and events through.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test(
    'X programs are offered no shared memory, which they could not reach',
    () {
      expect(XwaylandHost.command, contains('-extension MIT-SHM'));
    },
  );

  late WaylandServer server;
  late LinuxCompositor compositor;
  late FakeXServer x;
  late Program xwayland;
  late LinuxXwm xwm;
  late FakeClipboard clipboard;

  setUp(() async {
    server = WaylandServer();
    clipboard = FakeClipboard();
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
    server.close();
    compositor.dispose();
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

  test('a program can ask to stay in front, as VLC does', () async {
    x.setCards(0x200001, '_NET_WM_STATE', 'ATOM', [
      x.atom('_NET_WM_STATE_ABOVE'),
    ]);
    final window = await open(0x200001);
    expect(window.staysOnTop, isTrue);
    Future<bool> ask(int action) async {
      x.clientMessage(0x200001, x.atom('_NET_WM_STATE'), [
        action,
        x.atom('_NET_WM_STATE_ABOVE'),
        0,
        1,
        0,
      ]);
      await settle();
      // The program reads there whether it is.
      final (_, _, state) = x.properties[(0x200001, x.atom('_NET_WM_STATE'))]!;
      expect(
        state.buffer
            .asUint32List(state.offsetInBytes, state.length ~/ 4)
            .contains(x.atom('_NET_WM_STATE_ABOVE')),
        window.staysOnTop,
      );
      return window.staysOnTop;
    }

    expect(await ask(0), isFalse);
    expect(await ask(1), isTrue);
    expect(await ask(2), isFalse);
    // Focus, and what else Otter says of the window, leaves it.
    await ask(1);
    window.activated = true;
    await settle();
    expect(window.staysOnTop, isTrue);
  });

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

  test('sharp X programs draw the screen\'s pixels, in windows as big as '
      'before', () async {
    x.setText(FakeXServer.root, 'RESOURCE_MANAGER', '*color: red\n');
    compositor
      ..screen = (width: 900, height: 600)
      ..pixelRatio = 1.5
      ..sharpX = true;
    xwayland
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 0, [41])
      ..bind('wl_output', 4, 50)
      ..bind('zxdg_output_manager_v1', 3, 51)
      ..request(51, ZxdgOutputManagerV1.iface, 1, [52, 50]);
    List<Object?> last(int id, Interface iface, int opcode) => decodeArgs(
      iface.events[opcode].args,
      xwayland.events
          .lastWhere((e) => e.objectId == id && e.opcode == opcode)
          .body,
      [],
    );
    expect(last(52, ZxdgOutputV1.iface, 1), [1350, 900]);

    // Toolkits look for the density here. What was there stays.
    await settle();
    final (_, _, resources) =
        x.properties[(FakeXServer.root, x.atom('RESOURCE_MANAGER'))]!;
    expect(latin1.decode(resources), '*color: red\nXft.dpi:\t144\n');

    final window = await open(0x200001);
    final dir = Directory.systemTemp.createTempSync('otter_sharp');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a pool open until the server lets it go.
      }
    });
    window
      ..resize(200, 100)
      ..moveTo(20, 10);
    await settle();
    expect(x.geometry[0x200001], (x: 30, y: 15, width: 300, height: 150));

    // It draws all of them, and hears where the pointer is among them.
    final pool = File('${dir.path}/pool')
      ..writeAsBytesSync(Uint8List(300 * 150 * 4));
    xwayland
      ..bind('wl_shm', 1, 60)
      ..request(60, WlShm.iface, 0, [61, Fd(pool.openSync()), 300 * 150 * 4])
      ..request(61, WlShmPool.iface, 0, [62, 0, 300, 150, 1200, 0])
      ..request(10, WlSurface.iface, 1, [62, 0, 0])
      ..request(10, WlSurface.iface, 6, []);
    expect(window.surface.size, (width: 200.0, height: 100.0));
    window.pointerMove(100, 50);
    expect(last(41, WlPointer.iface, 0).sublist(2), [150.0, 75.0]);

    // Its menus sit where it put them.
    x
      ..createNotify(0x200005, x: 60, y: 45, overrideRedirect: true)
      ..mapNotify(0x200005, overrideRedirect: true);
    await settle();
    surfaceFor(30, 9);
    x.surfaceSerial(0x200005, 9);
    await settle();
    expect((window.popups.single.x, window.popups.single.y), (20.0, 20.0));

    compositor.sharpX = false;
    await settle();
    expect(x.geometry[0x200001]!.width, 200);
    expect(last(52, ZxdgOutputV1.iface, 1), [900, 600]);
  });

  test('text an X program copies goes on the device\'s clipboard', () async {
    x.selectionOwner(0x100, 0x200001, 'CLIPBOARD');
    await settle();
    final (wm, selection, listed, property) = x.conversions.single;
    expect(selection, x.atom('CLIPBOARD'));
    expect(listed, x.atom('TARGETS'), reason: 'what it can be pasted as');
    x
      ..setCards(wm, '_OTTER_SELECTION', 'ATOM', [
        x.atom('image/png'),
        x.atom('UTF8_STRING'),
      ])
      ..selectionNotify(wm, 'CLIPBOARD', listed, property);
    await settle();
    final target = x.conversions.last.$3;
    expect(target, x.atom('UTF8_STRING'));
    // The program answers in the window manager's property.
    x
      ..setText(wm, '_OTTER_SELECTION', 'Xin chào, Otter', type: 'UTF8_STRING')
      ..selectionNotify(wm, 'CLIPBOARD', target, property);
    await settle();
    expect(clipboard.text, 'Xin chào, Otter');
    expect(clipboard.secret, isFalse);
    expect(x.properties[(wm, property)], isNull, reason: 'read and deleted');

    // The window manager's own taking of the clipboard isn't a copy.
    x.selectionOwner(0x100, wm, 'CLIPBOARD');
    await settle();
    expect(x.conversions, hasLength(2));
  });

  test('an X password manager\'s password goes there as a secret', () async {
    x.selectionOwner(0x100, 0x200001, 'CLIPBOARD');
    await settle();
    final (wm, _, listed, property) = x.conversions.single;
    x
      ..setCards(wm, '_OTTER_SELECTION', 'ATOM', [
        x.atom('UTF8_STRING'),
        x.atom('x-kde-passwordManagerHint'),
      ])
      ..selectionNotify(wm, 'CLIPBOARD', listed, property);
    await settle();
    x
      ..setText(wm, '_OTTER_SELECTION', 'hunter2', type: 'UTF8_STRING')
      ..selectionNotify(wm, 'CLIPBOARD', x.conversions.last.$3, property);
    await settle();
    expect(clipboard.text, 'hunter2');
    expect(clipboard.secret, isTrue);
  });

  test('text of a program that lists no types is still copied', () async {
    x.selectionOwner(0x100, 0x200001, 'CLIPBOARD');
    await settle();
    final (wm, _, listed, property) = x.conversions.single;
    x.selectionNotify(wm, 'CLIPBOARD', listed, 0);
    await settle();
    expect(x.conversions.last.$3, x.atom('UTF8_STRING'));
    x
      ..setText(wm, '_OTTER_SELECTION', 'plain')
      ..selectionNotify(wm, 'CLIPBOARD', x.atom('UTF8_STRING'), property);
    await settle();
    expect(clipboard.text, 'plain');
  });

  group('pictures', () {
    late Directory dir;
    late Program program;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('otter_pictures');
      program = Program(server);
      openToplevel(program, 'Wayland');
      program
        ..bind('wl_seat', 7, 40)
        ..bind('wl_data_device_manager', 3, 50)
        ..request(50, WlDataDeviceManager.iface, 1, [51, 40]);
    });

    tearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a file open until the server lets it go.
      }
    });

    /// The newest offer the Wayland program was given, with its types.
    (int, List<String>) offer() {
      var id = 0;
      final types = <String>[];
      for (final event in program.events) {
        if (event.objectId == 51 && event.opcode == 0) {
          [id as int] = decodeArgs(
            WlDataDevice.iface.events[0].args,
            event.body,
            [],
          );
          types.clear();
        } else if (event.objectId == id && event.opcode == 0) {
          final [type as String] = decodeArgs(
            WlDataOffer.iface.events[0].args,
            event.body,
            [],
          );
          types.add(type);
        }
      }
      return (id, types);
    }

    /// X window 0x200001 copies a picture; the window manager's window.
    Future<int> copyInX() async {
      x.selectionOwner(0x100, 0x200001, 'CLIPBOARD');
      await settle();
      final (wm, _, listed, property) = x.conversions.last;
      x
        ..setCards(wm, '_OTTER_SELECTION', 'ATOM', [
          x.atom('TARGETS'),
          x.atom('image/png'),
          x.atom('image/bmp'),
        ])
        ..selectionNotify(wm, 'CLIPBOARD', listed, property);
      await settle();
      return wm;
    }

    /// The Wayland program pastes [type] into a file.
    (File, Fd) paste(String type) {
      final file = File('${dir.path}/pasted');
      final fd = Fd(file.openSync(mode: FileMode.write));
      program.request(offer().$1, WlDataOffer.iface, 1, [type, fd]);
      return (file, fd);
    }

    Future<void> closed(Fd fd) async {
      for (var i = 0; i < 500 && !fd.closed; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(fd.closed, isTrue);
    }

    test('go from an X program to a Wayland one', () async {
      compositor.windows.single.focus();
      final wm = await copyInX();
      expect(offer().$2, ['image/png', 'image/bmp']);
      expect(clipboard.text, isNull);

      final (file, fd) = paste('image/png');
      await settle();
      expect(x.conversions.last.$3, x.atom('image/png'));
      x
        ..setBytes(wm, '_OTTER_SELECTION', 'image/png', [1, 2, 3])
        ..selectionNotify(
          wm,
          'CLIPBOARD',
          x.atom('image/png'),
          x.atom('_OTTER_SELECTION'),
        );
      await closed(fd);
      expect(file.readAsBytesSync(), [1, 2, 3]);
      expect(program.failed, isFalse);
    });

    test('arrive whole when the X program sends them in parts', () async {
      compositor.windows.single.focus();
      final wm = await copyInX();
      final (file, fd) = paste('image/png');
      await settle();
      x
        ..setCards(wm, '_OTTER_SELECTION', 'INCR', [5])
        ..selectionNotify(
          wm,
          'CLIPBOARD',
          x.atom('image/png'),
          x.atom('_OTTER_SELECTION'),
        );
      await settle();
      for (final part in [
        [1, 2, 3],
        [4, 5],
        <int>[],
      ]) {
        expect(
          x.properties[(wm, x.atom('_OTTER_SELECTION'))],
          isNull,
          reason: 'the part before was taken',
        );
        x
          ..setBytes(wm, '_OTTER_SELECTION', 'image/png', part)
          ..propertyNotify(wm, '_OTTER_SELECTION');
        await settle();
      }
      await closed(fd);
      expect(file.readAsBytesSync(), [1, 2, 3, 4, 5]);
    });

    final noSockets = Platform.isWindows
        ? 'programs send through a Unix socket'
        : false;

    /// The Wayland program copies a picture, and an X program asks for it
    /// in its property P: the program's end to write it to.
    Future<RandomAccessFile> copyInWayland() async {
      final window = await open(0x200001);
      compositor.windows.first.focus();
      program
        ..request(50, WlDataDeviceManager.iface, 0, [60])
        ..request(60, WlDataSource.iface, 0, ['image/png'])
        ..request(51, WlDataDevice.iface, 1, [60, 0]);
      window.focus();
      await settle();
      final wm = x.owners[x.atom('CLIPBOARD')]!;
      x.selectionRequest(wm, 0x200001, 'CLIPBOARD', 'TARGETS', 'P');
      await settle();
      final targets = x.properties[(0x200001, x.atom('P'))]!.$3;
      expect(ByteData.sublistView(targets).buffer.asUint32List(), [
        x.atom('TARGETS'),
        x.atom('image/png'),
      ]);
      program.received.clear();
      x.selectionRequest(wm, 0x200001, 'CLIPBOARD', 'image/png', 'P');
      for (var i = 0; i < 500 && program.received.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return program.received.single.handle.toFile();
    }

    /// Waits for the window manager to put something in P.
    Future<(int, int, Uint8List)> arrived() async {
      final key = (0x200001, x.atom('P'));
      for (var i = 0; i < 500 && !x.properties.containsKey(key); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return x.properties.remove(key)!;
    }

    test('go from a Wayland program to an X one', () async {
      final end = await copyInWayland();
      x.properties.clear();
      end
        ..writeFromSync([1, 2, 3])
        ..closeSync();
      final (type, _, bytes) = await arrived();
      expect(type, x.atom('image/png'));
      expect(bytes, [1, 2, 3]);
      expect(x.sentEvents.last.$2.getUint32(20, Endian.little), x.atom('P'));
    }, skip: noSockets);

    test('too big for one request go to an X program in parts', () async {
      final end = await copyInWayland();
      x.properties.clear();
      final picture = Uint8List.fromList([
        for (var i = 0; i < 600 * 1024; i++) i % 251,
      ]);
      // The socket takes some at a time.
      for (var at = 0; at < picture.length;) {
        final to = math.min(at + 1024, picture.length);
        try {
          end.writeFromSync(picture, at, to);
          at = to;
        } on FileSystemException {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
      }
      end.closeSync();
      final (first, _, _) = await arrived();
      expect(first, x.atom('INCR'));
      final bytes = BytesBuilder();
      var parts = 0;
      while (true) {
        x.propertyNotify(0x200001, 'P', deleted: true);
        final (type, _, part) = await arrived();
        expect(type, x.atom('image/png'));
        if (part.isEmpty) break;
        parts++;
        bytes.add(part);
      }
      expect(parts, 3);
      expect(bytes.takeBytes(), picture);
    }, skip: noSockets);

    test('stay with the X program that copied them, until something else is '
        'copied', () async {
      final window = await open(0x200001);
      final clipboardAtom = x.atom('CLIPBOARD');
      x.owners.remove(clipboardAtom);
      await copyInX();
      window.focus();
      await settle();
      expect(x.owners[clipboardAtom], isNull);

      // Text copied in Notes, say.
      compositor.windows.first.focus();
      clipboard
        ..text = 'newer'
        ..copies = 1;
      window.focus();
      await settle();
      expect(x.owners[clipboardAtom], isNotNull);
      compositor.windows.first.focus();
      expect(offer().$2, contains('text/plain;charset=utf-8'));
    });

    test('go from an X program to the device, and back', () async {
      clipboard.hasPictures = true;
      final wm = await copyInX();
      expect(x.conversions.last.$3, x.atom('image/png'));
      x
        ..setBytes(wm, '_OTTER_SELECTION', 'image/png', [1, 2, 3])
        ..selectionNotify(
          wm,
          'CLIPBOARD',
          x.atom('image/png'),
          x.atom('_OTTER_SELECTION'),
        );
      await settle();
      expect(clipboard.picture, {
        'image/png': [1, 2, 3],
      });

      // An Android app copies another.
      clipboard.copyPicture({
        'image/png': [9],
      });
      (await open(0x200001)).focus();
      await settle();
      expect(x.owners[x.atom('CLIPBOARD')], wm);
      x.selectionRequest(wm, 0x200001, 'CLIPBOARD', 'image/png', 'P');
      await settle();
      expect(x.properties[(0x200001, x.atom('P'))]!.$3, [9]);
    });

    test('end with the X program that copied them', () async {
      compositor.windows.single.focus();
      await copyInX();
      expect(offer().$2, contains('image/png'));
      x.selectionOwner(0x100, 0, 'CLIPBOARD');
      await settle();
      expect(offer().$2, contains('text/plain;charset=utf-8'));
    });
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

  group('dragging', () {
    late Directory dir;
    late Program program;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('otter_x_drag');
      program = Program(server);
      openToplevel(program, 'Wayland');
      program
        ..bind('wl_seat', 7, 40)
        ..request(40, WlSeat.iface, 0, [41])
        ..bind('wl_data_device_manager', 3, 50)
        ..request(50, WlDataDeviceManager.iface, 1, [51, 40]);
      drawPicture(
        program,
        File('${dir.path}/wayland'),
        surface: 6,
        pool: 30,
        buffer: 31,
        width: 200,
        height: 100,
      );
      xwayland
        ..bind('wl_seat', 7, 40)
        ..request(40, WlSeat.iface, 0, [41])
        ..bind('wl_shm', 1, 60);
    });

    tearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a file open until the server lets it go.
      }
    });

    /// X window 0x200001, 100 × 100, which takes drags.
    Future<LinuxWindow> openX() async {
      x.setCards(0x200001, 'XdndAware', 'ATOM', [5]);
      final window = await open(0x200001);
      final pool = File('${dir.path}/x')
        ..writeAsBytesSync(Uint8List(100 * 100 * 4));
      xwayland
        ..request(60, WlShm.iface, 0, [61, Fd(pool.openSync()), 40000])
        ..request(61, WlShmPool.iface, 0, [62, 0, 100, 100, 400, 0])
        ..request(10, WlSurface.iface, 1, [62, 0, 0])
        ..request(10, WlSurface.iface, 6, []);
      return window;
    }

    /// The data of the messages called [name] sent to [window].
    List<List<int>> messages(int window, String name) => [
      for (final (to, type, data) in x.sent)
        if (to == window && type == x.atom(name)) data,
    ];

    List<Object?> last(Program p, Interface iface, int id, int opcode) =>
        decodeArgs(
          iface.events[opcode].args,
          p.events
              .lastWhere((e) => e.objectId == id && e.opcode == opcode)
              .body,
          [],
        );

    test('from a Wayland program into an X one', () async {
      final target = await openX()
        ..moveTo(300, 200);
      await settle();
      final from = compositor.windows.first
        ..pointerMove(10, 10)
        ..pointerButton(0x110, pressed: true);
      program
        ..request(50, WlDataDeviceManager.iface, 0, [70])
        ..request(70, WlDataSource.iface, 0, ['text/uri-list'])
        ..request(51, WlDataDevice.iface, 0, [70, 6, null, 0]);
      final drag = from.drag!..move(target, 10, 20);
      await settle();
      final [wm, version, type, ...] = messages(0x200001, 'XdndEnter').single;
      expect(version, 5 << 24);
      expect(type, x.atom('text/uri-list'));
      expect(x.owners[x.atom('XdndSelection')], wm);
      expect(messages(0x200001, 'XdndPosition').single, [
        wm,
        0,
        310 << 16 | 220,
        0,
        x.atom('XdndActionCopy'),
      ]);

      // It takes it, and gets the next position only after it answered.
      drag
        ..move(target, 11, 20)
        ..move(target, 12, 20);
      expect(messages(0x200001, 'XdndPosition'), hasLength(1));
      void status() => x.clientMessage(wm, x.atom('XdndStatus'), [
        0x200001,
        1,
        0,
        0,
        x.atom('XdndActionCopy'),
      ]);
      status();
      await settle();
      expect(messages(0x200001, 'XdndPosition').last[2], 312 << 16 | 220);
      expect(last(program, WlDataSource.iface, 70, 0), ['text/uri-list']);

      // Let go before the last answer, it's dropped with it.
      drag.drop();
      expect(from.drag, isNull);
      expect(messages(0x200001, 'XdndDrop'), isEmpty);
      status();
      await settle();
      expect(messages(0x200001, 'XdndDrop'), hasLength(1));
      expect(program.count(70, 3), 1);
      x.clientMessage(wm, x.atom('XdndFinished'), [
        0x200001,
        1,
        x.atom('XdndActionCopy'),
      ]);
      await settle();
      expect(program.count(70, 4), 1, reason: 'finished');
      expect(program.count(70, 2), 0, reason: 'not cancelled');
    });

    test('files of the device into an X program', () async {
      final target = await openX();
      target.dragFiles(['/root/a'])!.move(target, 10, 20);
      await settle();
      final [wm, _, type, ...] = messages(0x200001, 'XdndEnter').single;
      expect(type, x.atom('text/uri-list'));
      expect(target.dragFiles(['/root/b']), isNull, reason: 'one at a time');
      x.clientMessage(wm, x.atom('XdndStatus'), [
        0x200001,
        1,
        0,
        0,
        x.atom('XdndActionCopy'),
      ]);
      await settle();
      target.drag!.drop();
      await settle();
      expect(messages(0x200001, 'XdndDrop'), hasLength(1));
      expect(target.drag, isNull);
    });

    test('into an X program that doesn\'t take it is cancelled', () async {
      final target = await openX();
      final from = compositor.windows.first
        ..pointerMove(10, 10)
        ..pointerButton(0x110, pressed: true);
      program
        ..request(50, WlDataDeviceManager.iface, 0, [70])
        ..request(70, WlDataSource.iface, 0, ['text/uri-list'])
        ..request(51, WlDataDevice.iface, 0, [70, 6, null, 0]);
      from.drag!.move(target, 10, 20);
      await settle();
      final wm = messages(0x200001, 'XdndEnter').single.first;
      x.clientMessage(wm, x.atom('XdndStatus'), [0x200001, 0, 0, 0, 0]);
      await settle();
      from.drag!.drop();
      await settle();
      expect(messages(0x200001, 'XdndDrop'), isEmpty);
      expect(messages(0x200001, 'XdndLeave'), hasLength(1));
      expect(program.count(70, 2), 1);
    });

    /// The X window lets the person drag a picture, first over the Wayland
    /// one: the window that covers the X screen.
    Future<(LinuxDrag, int)> dragOutOfX(LinuxWindow from) async {
      from
        ..pointerMove(10, 10)
        ..pointerButton(0x110, pressed: true);
      x.selectionOwner(0x100, 0x200001, 'XdndSelection');
      await settle();
      final drag = from.drag!
        ..move(compositor.windows.first, 20, 30)
        ..follow(-50, 30);
      await settle();
      expect(last(xwayland, WlPointer.iface, 41, 2).sublist(1), [-50.0, 30.0]);
      final cover = x.mapped.singleWhere(
        (id) =>
            x.properties.containsKey((id, x.atom('XdndAware'))) &&
            id != 0x200001,
      );
      x
        ..clientMessage(cover, x.atom('XdndEnter'), [
          0x200001,
          5 << 24,
          x.atom('image/png'),
          0,
          0,
        ])
        ..clientMessage(cover, x.atom('XdndPosition'), [0x200001, 0, 0, 0, 0]);
      await settle();
      return (drag, cover);
    }

    test('from an X program into a Wayland one', () async {
      final from = await openX();
      final (drag, cover) = await dragOutOfX(from);
      expect(messages(0x200001, 'XdndStatus').last[1] & 1, 0);
      final offer = last(program, WlDataDevice.iface, 51, 0).single! as int;
      expect(last(program, WlDataOffer.iface, offer, 0), ['image/png']);
      final [_, _, dx, dy, _] = last(program, WlDataDevice.iface, 51, 1);
      expect([dx, dy], [20.0, 30.0]);
      program
        ..request(offer, WlDataOffer.iface, 4, [1, 1])
        ..request(offer, WlDataOffer.iface, 0, [0, 'image/png']);
      await settle();
      expect(messages(0x200001, 'XdndStatus').last[1] & 1, 1);

      drag.drop();
      expect(xwayland.count(41, 3), 2, reason: 'the program hears it let go');
      expect(program.count(51, 4), 0, reason: 'until it says so');
      x.clientMessage(cover, x.atom('XdndDrop'), [0x200001, 0, 0]);
      await settle();
      expect(program.count(51, 4), 1);
      expect(from.drag, isNull);

      final file = File('${dir.path}/got');
      final fd = Fd(file.openSync(mode: FileMode.write));
      program.request(offer, WlDataOffer.iface, 1, ['image/png', fd]);
      await settle();
      final (wm, selection, target, property) = x.conversions.last;
      expect(selection, x.atom('XdndSelection'));
      x
        ..setBytes(wm, '_OTTER_SELECTION', 'image/png', [1, 2, 3])
        ..selectionNotify(wm, 'XdndSelection', target, property);
      for (var i = 0; i < 500 && !fd.closed; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(file.readAsBytesSync(), [1, 2, 3]);
      expect(messages(0x200001, 'XdndFinished'), isEmpty);
      program.request(offer, WlDataOffer.iface, 3, []);
      await settle();
      expect(messages(0x200001, 'XdndFinished').single[1], 1);
      expect(x.mapped, isNot(contains(cover)));
    });

    test('out of an X program keeps its picture at the pointer', () async {
      final from = (await openX())
        ..moveTo(300, 200)
        ..pointerMove(10, 10)
        ..pointerButton(0x110, pressed: true);
      x.selectionOwner(0x100, 0x200001, 'XdndSelection');
      await settle();
      // It shows before the pointer left the window it was pressed in.
      x
        ..createNotify(0x200005, x: 306, y: 208, overrideRedirect: true)
        ..setCards(0x200005, '_NET_WM_WINDOW_TYPE', 'ATOM', [
          x.atom('_NET_WM_WINDOW_TYPE_DND'),
        ])
        ..mapNotify(0x200005, overrideRedirect: true);
      await settle();
      surfaceFor(30, 9);
      x.surfaceSerial(0x200005, 9);
      await settle();
      expect(from.popups, isEmpty);
      expect(from.drag!.icon, isNotNull);
      expect(from.drag!.iconOffset, (x: -4, y: -2));
    });

    test('between X windows is theirs', () async {
      final from = await openX();
      final (drag, cover) = await dragOutOfX(from);
      drag.move(from, 10, 10);
      await settle();
      expect(x.mapped, isNot(contains(cover)));
      expect(program.count(51, 2), 1, reason: 'it left the Wayland one');
      drag.drop();
      await settle();
      expect(from.drag, isNull);
      expect(messages(0x200001, 'XdndFinished'), isEmpty);
    });
  });
}
