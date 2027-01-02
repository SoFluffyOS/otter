import 'dart:io';
import 'dart:typed_data';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

/// Records what a window's content asked of it.
class Actions implements WindowActions {
  final asked = <String>[];

  @override
  void beginMove() => asked.add('move');

  @override
  void beginResize(int horizontal, int vertical) =>
      asked.add('resize $horizontal $vertical');

  @override
  void activate() => asked.add('activate');

  @override
  void minimize() => asked.add('minimize');

  @override
  void maximize({bool maximized = true}) =>
      asked.add(maximized ? 'maximize' : 'restore');

  /// Whether the window has room for its content to grow.
  bool room = false;

  @override
  bool grow(Size content) {
    asked.add('grow ${content.width} ${content.height}');
    return room;
  }

  @override
  void showMenu() => asked.add('menu');
}

void main() {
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
  });

  tearDown(() {
    controller.dispose();
    apps.dispose();
    server.close();
    compositor.dispose();
  });

  /// The states in the program's last xdg_toplevel.configure.
  List<int> states() {
    final configure = program.events.lastWhere(
      (e) => e.objectId == 8 && e.opcode == 0,
    );
    final bytes =
        decodeArgs(XdgToplevel.iface.events[0].args, configure.body, [])[2]!
            as Uint8List;
    final data = ByteData.sublistView(bytes);
    return [
      for (var i = 0; i < bytes.length; i += 4) data.getUint32(i, Endian.host),
    ];
  }

  testWidgets('a dialog of one size gets a window of that size', (t) async {
    openToplevel(program, 'Dialog');
    await t.pump();
    final surface = controller.windows.single.surface!;
    expect(surface.fixedSize.value, isNull);
    program.request(8, XdgToplevel.iface, 7, [300, 200]);
    expect(surface.fixedSize.value, isNull, reason: 'it can still shrink');
    program.request(8, XdgToplevel.iface, 8, [300, 200]);
    expect(surface.fixedSize.value, const Size(300, 200));
    program.request(8, XdgToplevel.iface, 8, [100, 100]);
    expect(surface.fixedSize.value, isNull);
  });

  testWidgets('a window opens at the size its program draws first', (t) async {
    final dir = Directory.systemTemp.createTempSync('otter_open');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a pool open until the server lets it go.
      }
    });

    /// The size in [program]'s last xdg_toplevel.configure.
    List<Object?> asked(Program program) {
      final configure = program.events.lastWhere(
        (e) => e.objectId == 8 && e.opcode == 0,
      );
      final args = XdgToplevel.iface.events[0].args;
      return decodeArgs(args, configure.body, []).sublist(0, 2);
    }

    Future<void> draw(Program program, int width, int height) async {
      await t.runAsync(() async {
        drawPicture(
          program,
          File('${dir.path}/$width'),
          surface: 6,
          pool: 30,
          buffer: 31,
          width: width,
          height: height,
        );
      });
      await t.pump();
    }

    openToplevel(program, 'Calculator');
    await t.pump();
    final surface = controller.windows.single.surface!;
    surface.onSize!(const Size(600, 400), 1);
    expect(asked(program), [0, 0], reason: 'the program chooses');
    await draw(program, 402, 316);
    expect(surface.openingSize.value, const Size(402, 316));
    expect(asked(program), [402, 316]);
    // As far as there is room, which the desktop says.
    surface.onSize!(const Size(402, 300), 1);
    expect(asked(program), [402, 300]);

    // One the person placed already is as large as that.
    final other = Program(server);
    openToplevel(other, 'Editor');
    await t.pump();
    final placed = controller.windows.last;
    controller.snap(placed.id, left: true);
    placed.surface!.onSize!(const Size(400, 560), 1);
    expect(asked(other), [400, 560]);
    await draw(other, 500, 200);
    expect(placed.surface!.openingSize.value, isNull);
    expect(asked(other), [400, 560]);
  });

  testWidgets('a window grows with a program that makes itself larger, or '
      'the program is asked for its size again', (t) async {
    final dir = Directory.systemTemp.createTempSync('otter_grow');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a pool open until the server lets it go.
      }
    });
    openToplevel(program, 'Image editor');
    await t.pump();
    final surface = controller.windows.single.surface!;
    final actions = Actions();
    surface
      ..actions = actions
      ..onSize!(const Size(600, 400), 1);

    var pool = 30;

    /// Answers the newest size Otter asked for with a picture.
    Future<void> draw(int width, int height) async {
      final event = program.events.lastWhere(
        (e) => e.objectId == 7 && e.opcode == 0,
      );
      program.request(
        7,
        XdgSurface.iface,
        4,
        decodeArgs(XdgSurface.iface.events[0].args, event.body, []),
      );
      await t.runAsync(() async {
        drawPicture(
          program,
          File('${dir.path}/pool$pool'),
          surface: 6,
          pool: pool,
          buffer: pool + 1,
          width: width,
          height: height,
        );
      });
      pool += 2;
      await t.pump();
    }

    int configures() =>
        program.events.where((e) => e.objectId == 8 && e.opcode == 0).length;

    await draw(600, 400);
    // A terminal that leaves out part of a line has what it needs.
    await draw(590, 380);
    expect(actions.asked, isEmpty);

    actions.room = true;
    var before = configures();
    await draw(900, 380);
    expect(actions.asked, ['grow 900.0 380.0']);
    expect(configures(), before, reason: 'the new size asks it');
    actions.asked.clear();

    // With the window as large as it gets, it hears its size again, once.
    actions.room = false;
    before = configures();
    await draw(1000, 700);
    expect(actions.asked, ['grow 1000.0 700.0']);
    expect(configures(), before + 1);
    await draw(1000, 700);
    await draw(600, 400);
    await draw(1000, 700);
    expect(actions.asked, hasLength(1));
    expect(configures(), before + 1, reason: 'not over and over');
    expect(program.failed, isFalse);
  });

  testWidgets('a program says how small its window can be', (t) async {
    openToplevel(program, 'Image editor');
    await t.pump();
    final surface = controller.windows.single.surface!;
    expect(surface.minimumSize.value, Size.zero);
    program.request(8, XdgToplevel.iface, 8, [618, 533]);
    expect(surface.minimumSize.value, const Size(618, 533));
  });

  testWidgets('a program that draws its own frame gets a window without '
      'one, and one that asks for Otter\'s keeps it', (t) async {
    openToplevel(program, 'Header bar');
    await t.pump();
    expect(compositor.windows.single.drawsFrame, isTrue);
    expect(controller.windows.single.surface!.frameless.value, isTrue);

    // A dialog that can't grow keeps Otter's title bar, to close it by.
    program.request(8, XdgToplevel.iface, 7, [300, 200]);
    expect(controller.windows.single.surface!.frameless.value, isFalse);
    program.request(8, XdgToplevel.iface, 7, [0, 0]);
    expect(controller.windows.single.surface!.frameless.value, isTrue);
    // The limit GTK gives Firefox, which no screen reaches.
    // It's lower where the graphics chip draws smaller pictures.
    for (final chip in const [16384, 8192, 4096]) {
      program.request(8, XdgToplevel.iface, 7, [chip - 52, chip - 52]);
      expect(controller.windows.single.surface!.frameless.value, isTrue);
    }

    final framed = Program(server);
    framed
      ..request(1, WlDisplay.iface, 1, [2])
      ..bind('wl_compositor', 6, 3)
      ..bind('xdg_wm_base', 6, 5)
      ..bind('zxdg_decoration_manager_v1', 1, 30)
      ..request(3, WlCompositor.iface, 0, [6])
      ..request(5, XdgWmBase.iface, 2, [7, 6])
      ..request(7, XdgSurface.iface, 1, [8])
      ..request(30, ZxdgDecorationManagerV1.iface, 1, [31, 8])
      ..request(6, WlSurface.iface, 6, []);
    await t.pump();
    expect(compositor.windows.last.drawsFrame, isFalse);
    expect(controller.windows.last.surface!.frameless.value, isFalse);

    // It would rather draw its own, as Chromium has a setting for.
    void mode(int mode) =>
        framed.request(31, ZxdgToplevelDecorationV1.iface, 1, [mode]);
    mode(ZxdgToplevelDecorationV1Mode.clientSide);
    expect(controller.windows.last.surface!.frameless.value, isTrue);
    mode(ZxdgToplevelDecorationV1Mode.serverSide);
    expect(controller.windows.last.surface!.frameless.value, isFalse);
    expect(framed.failed, isFalse);

    // One that says so before its window shows.
    final tabs = Program(server);
    tabs
      ..request(1, WlDisplay.iface, 1, [2])
      ..bind('wl_compositor', 6, 3)
      ..bind('xdg_wm_base', 6, 5)
      ..bind('zxdg_decoration_manager_v1', 1, 30)
      ..request(3, WlCompositor.iface, 0, [6])
      ..request(5, XdgWmBase.iface, 2, [7, 6])
      ..request(7, XdgSurface.iface, 1, [8])
      ..request(30, ZxdgDecorationManagerV1.iface, 1, [31, 8])
      ..request(31, ZxdgToplevelDecorationV1.iface, 1, [
        ZxdgToplevelDecorationV1Mode.clientSide,
      ])
      ..request(6, WlSurface.iface, 6, []);
    await t.pump();
    expect(controller.windows.last.surface!.frameless.value, isTrue);
  });

  testWidgets('a program without a frame of any kind gets Otter\'s', (t) async {
    final dir = Directory.systemTemp.createTempSync('otter_frame');
    addTearDown(() {
      // Windows keeps the pool open until the server lets it go.
      server.close();
      dir.deleteSync(recursive: true);
    });
    void draw(int pool) => drawPicture(
      program,
      File('${dir.path}/pool$pool'),
      surface: 6,
      pool: pool,
      buffer: pool + 1,
    );
    openToplevel(program, 'Benchmark');
    await t.pump();
    final surface = controller.windows.single.surface!;
    expect(surface.frameless.value, isTrue, reason: 'nothing known yet');
    draw(30);
    expect(surface.frameless.value, isFalse);

    // It says where its window is after all, so it does draw a frame.
    program.request(7, XdgSurface.iface, 3, [4, 4, 56, 56]);
    draw(40);
    expect(surface.frameless.value, isTrue);
    draw(50);
    expect(surface.frameless.value, isTrue);
    expect(program.failed, isFalse);
  });

  testWidgets('programs are told the desktop\'s size as their screen\'s', (
    t,
  ) async {
    openToplevel(program, 'Sized');
    await t.pump();
    final surface = controller.windows.single.surface!;
    controller.viewport(const Size(412, 780));
    surface.onSize!(const Size(400, 700), 2);
    expect(compositor.screen, (width: 412.0, height: 780.0));
    // The on-screen keyboard takes nothing of it.
    controller.viewport(const Size(412, 400), transient: true);
    expect(compositor.screen, (width: 412.0, height: 780.0));
  });

  testWidgets('its header bar moves, sizes, maximizes and minimizes the '
      'window, and opens its menu', (t) async {
    openToplevel(program, 'Header bar');
    await t.pump();
    final actions = Actions();
    controller.windows.single.surface!.actions = actions;
    program
      ..bind('wl_seat', 7, 40)
      ..request(8, XdgToplevel.iface, 5, [40, 1])
      ..request(8, XdgToplevel.iface, 6, [40, 1, XdgToplevelResizeEdge.left])
      ..request(8, XdgToplevel.iface, 6, [
        40,
        1,
        XdgToplevelResizeEdge.bottomRight,
      ])
      ..request(8, XdgToplevel.iface, 6, [40, 1, XdgToplevelResizeEdge.top])
      ..request(8, XdgToplevel.iface, 9, [])
      ..request(8, XdgToplevel.iface, 10, [])
      ..request(8, XdgToplevel.iface, 13, [])
      ..request(8, XdgToplevel.iface, 4, [40, 1, 10, 10]);
    expect(actions.asked, [
      'move',
      'resize -1 0',
      'resize 1 1',
      'resize 0 -1',
      'maximize',
      'restore',
      'minimize',
      'menu',
    ]);
    expect(program.failed, isFalse);
  });

  testWidgets('the program hears when its window has the focus and how it '
      'is placed', (t) async {
    openToplevel(program, 'Header bar');
    await t.pump();
    final window = controller.windows.single;
    final surface = window.surface!;
    surface.setActivity(visible: true, focused: true);
    expect(states(), [XdgToplevelState.activated]);

    surface.onPlacement!(Placement.maximized);
    expect(
      states(),
      unorderedEquals([XdgToplevelState.activated, XdgToplevelState.maximized]),
    );
    surface.onPlacement!(Placement.topLeft);
    expect(
      states(),
      unorderedEquals([
        XdgToplevelState.activated,
        XdgToplevelState.tiledLeft,
        XdgToplevelState.tiledTop,
      ]),
    );
    surface.onPlacement!(Placement.right);
    expect(
      states(),
      unorderedEquals([
        XdgToplevelState.activated,
        XdgToplevelState.tiledRight,
        XdgToplevelState.tiledTop,
        XdgToplevelState.tiledBottom,
      ]),
    );
    surface
      ..onPlacement!(Placement.floating)
      ..setActivity(visible: true, focused: false);
    expect(states(), isEmpty);
  });
}
