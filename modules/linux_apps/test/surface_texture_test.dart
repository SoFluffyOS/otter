import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_pictures/testing.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;
  late Program program;
  late FakeTextures textures;
  late LinuxWindow window;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_texture');
    textures = FakeTextures();
    server = WaylandServer();
    compositor = LinuxCompositor(server, textures: textures);
    program = Program(server);
    openToplevel(program, 'Drawn by Android');
    window = compositor.windows.single;
  });

  tearDown(() {
    server.close();
    compositor.dispose();
    expect(textures.held, isEmpty, reason: 'every memory is let go of');
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps a pool open until the server lets it go.
    }
  });

  /// Draws a picture from pool 100 + [number] and buffer 200 + [number],
  /// whose memory has [number] as its descriptor.
  void draw(
    int number, {
    int surface = 6,
    int width = 64,
    int height = 64,
    int format = WlShmFormat.xrgb8888,
    (int, int)? rows,
  }) {
    if (rows case (final top, final bottom)) {
      program.request(surface, WlSurface.iface, 9, [
        0,
        top,
        width,
        bottom - top,
      ]);
    }
    drawPicture(
      program,
      File('${dir.path}/$number'),
      surface: surface,
      pool: 100 + number,
      buffer: 200 + number,
      width: width,
      height: height,
      format: format,
      number: number,
    );
  }

  int released(int number) => program.count(200 + number, 0);

  /// Lets everything that's on its way arrive.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.pump();
    }
  }

  Future<void> show(WidgetTester t) => t.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: LinuxSurfaceView(surface: window.surface),
      ),
    ),
  );

  testWidgets('a picture shows in a texture, and the program has its buffer '
      'back once it does', (t) async {
    await show(t);
    final busy = textures.busy = Completer<void>();
    program.request(6, WlSurface.iface, 3, [11]);
    draw(1);
    await settle(t);
    expect(window.frame!.width, 64);
    expect(window.frame!.pixels, isNull);
    expect(find.byType(Texture), findsNothing);
    expect(released(1), 0);
    expect(program.count(11, 0), 0, reason: 'it would draw in another one');

    busy.complete();
    await settle(t);
    expect(released(1), 1);
    expect(program.count(11, 0), 1);
    expect(textures.made.single.shown, [(1, 0, 64)]);
    expect(t.widget<Texture>(find.byType(Texture)).textureId, 1);
    expect(t.getSize(find.byType(Texture)), const Size(64, 64));
    expect(program.failed, isFalse);
  });

  testWidgets('only the rows that changed are drawn again', (t) async {
    draw(1);
    await settle(t);
    draw(2, rows: (10, 20));
    await settle(t);
    draw(3, rows: (0, 900));
    await settle(t);
    expect(textures.made.single.shown, [(1, 0, 64), (2, 10, 20), (3, 0, 64)]);
  });

  testWidgets('of pictures that come faster than they show, the newest does, '
      'with what changed in all of them', (t) async {
    draw(1);
    await settle(t);
    final busy = textures.busy = Completer<void>();
    draw(2, rows: (0, 4));
    draw(3, rows: (10, 20));
    draw(4, rows: (30, 40));
    expect(released(3), 1, reason: 'it is never shown');
    busy.complete();
    await settle(t);
    expect(textures.made.single.shown, [(1, 0, 64), (2, 0, 4), (4, 10, 40)]);
    expect([for (var i = 1; i <= 4; i++) released(i)], [1, 1, 1, 1]);
  });

  testWidgets('another size or format takes another texture', (t) async {
    await show(t);
    draw(1);
    await settle(t);
    draw(2, width: 32, rows: (0, 1));
    await settle(t);
    draw(3, width: 32, format: WlShmFormat.argb8888, rows: (0, 1));
    await settle(t);
    final [first, second, third] = textures.made;
    expect(second.shown, [(2, 0, 64)]);
    expect(third.shown, [(3, 0, 64)]);
    expect([first.solid, second.solid, third.solid], [true, true, false]);
    expect([first.disposed, second.disposed], [true, true]);
    expect(third.disposed, isFalse);
    expect(t.widget<Texture>(find.byType(Texture)).textureId, 3);
  });

  testWidgets('a picture cropped and stretched by a viewport is a part of '
      'the texture', (t) async {
    await show(t);
    program
      ..bind('wp_viewporter', 1, 50)
      ..request(50, WpViewporter.iface, 1, [51, 6])
      ..request(51, WpViewport.iface, 1, [16.0, 8.0, 32.0, 32.0])
      ..request(51, WpViewport.iface, 2, [64, 64]);
    draw(1);
    await settle(t);
    expect(program.failed, isFalse);
    expect(t.getSize(find.byType(LinuxSurfaceView)), const Size(64, 64));
    expect(
      t.getRect(find.byType(Texture)),
      const Rect.fromLTWH(-32, -16, 128, 128),
    );
  });

  testWidgets('a picture that Android took away is drawn again, even from a '
      'pool that is gone', (t) async {
    draw(1);
    await settle(t);
    program
      ..request(201, WlBuffer.iface, 0, [])
      ..request(101, WlShmPool.iface, 1, []);
    expect(textures.held, {1});
    draw(2, rows: (0, 1));
    await settle(t);
    expect(textures.held, {2}, reason: 'the next picture took its place');
    program
      ..request(202, WlBuffer.iface, 0, [])
      ..request(102, WlShmPool.iface, 1, []);
    textures.made.single.onEmptied!();
    await settle(t);
    expect(textures.made.single.shown, [(1, 0, 64), (2, 0, 1), (2, 0, 64)]);
  });

  testWidgets('a program can take its picture away and bring one back', (
    t,
  ) async {
    await show(t);
    draw(1);
    await settle(t);
    final busy = textures.busy = Completer<void>();
    draw(2);
    program
      ..request(6, WlSurface.iface, 1, [0, 0, 0])
      ..request(6, WlSurface.iface, 6, []);
    expect(released(2), 1);
    busy.complete();
    await settle(t);
    expect(find.byType(Texture), findsNothing);
    expect(textures.made.single.disposed, isTrue);

    program.request(6, WlSurface.iface, 6, []);
    draw(3, rows: (0, 1));
    await settle(t);
    expect(textures.made.last.shown, [(3, 0, 64)]);
    expect(find.byType(Texture), findsOneWidget);
  });

  testWidgets('a synchronized subsurface keeps its buffer until its parent '
      'commits', (t) async {
    draw(1);
    program
      ..bind('wl_subcompositor', 1, 20)
      ..request(3, WlCompositor.iface, 0, [21])
      ..request(20, WlSubcompositor.iface, 1, [22, 21, 6]);
    draw(2, surface: 21, rows: (0, 4));
    draw(3, surface: 21, rows: (8, 9));
    await settle(t);
    expect((released(2), released(3)), (1, 0));
    expect(textures.made, hasLength(1));
    program.request(6, WlSurface.iface, 6, []);
    await settle(t);
    expect(released(3), 1);
    expect(textures.made.last.shown, [(3, 0, 64)]);

    // One that waits when the program ends is let go of too.
    draw(4, surface: 21);
  });

  testWidgets('pictures go through Dart from the first one that can\'t show', (
    t,
  ) async {
    await show(t);
    draw(1);
    await settle(t);
    textures.broken = true;
    draw(2, rows: (0, 1));
    await settle(t);
    expect(window.frame!.pixels, hasLength(64 * 64 * 4));
    expect(released(2), 1);
    expect(textures.made.single.disposed, isTrue);
    draw(3);
    expect(window.frame!.pixels, isNotNull);
    expect(released(3), 1, reason: 'at once');
    await settle(t);
    expect(find.byType(Texture), findsNothing);
  });

  testWidgets('without a texture, or a descriptor to read, pictures go '
      'through Dart', (t) async {
    textures.none = true;
    draw(1);
    await settle(t);
    expect(window.frame!.pixels, isNotNull);
    expect(released(1), 1);
  });

  testWidgets('the last picture stays for a window that is closing', (t) async {
    await show(t);
    draw(1);
    await settle(t);
    program
      ..request(8, XdgToplevel.iface, 0, [])
      ..request(7, XdgSurface.iface, 0, [])
      ..request(6, WlSurface.iface, 0, []);
    await settle(t);
    expect(textures.made.single.disposed, isFalse);
    await t.pumpWidget(const SizedBox());
    await settle(t);
    expect(textures.made.single.disposed, isTrue);
  });
}
