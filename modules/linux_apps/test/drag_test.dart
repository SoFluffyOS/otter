import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_drag');
    server = WaylandServer();
    compositor = LinuxCompositor(server);
  });

  tearDown(() {
    server.close();
    compositor.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps a pool open until the server lets it go.
    }
  });

  /// A program with a 200 × 100 window, a pointer 41, a touchscreen 42 when
  /// it takes [touch], and a data device 51.
  Program open(String title, {bool touch = false}) {
    final program = Program(server);
    openToplevel(program, title);
    program
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 0, [41])
      ..bind('wl_data_device_manager', 3, 50)
      ..request(50, WlDataDeviceManager.iface, 1, [51, 40]);
    if (touch) program.request(40, WlSeat.iface, 2, [42]);
    drawPicture(
      program,
      File('${dir.path}/$title'),
      surface: 6,
      pool: 30,
      buffer: 31,
      width: 200,
      height: 100,
    );
    return program;
  }

  /// [program] lets the person drag source 60, a picture it can copy or
  /// move, with [icon] as its picture.
  void startDrag(Program program, {int serial = 0, int? icon}) => program
    ..request(50, WlDataDeviceManager.iface, 0, [60])
    ..request(60, WlDataSource.iface, 0, ['image/png'])
    ..request(60, WlDataSource.iface, 2, [1 | 2])
    ..request(51, WlDataDevice.iface, 0, [60, 6, icon, serial]);

  /// The last event [opcode] of [id], decoded.
  List<Object?> last(Program program, Interface iface, int id, int opcode) =>
      decodeArgs(
        iface.events[opcode].args,
        program.events
            .lastWhere((e) => e.objectId == id && e.opcode == opcode)
            .body,
        [],
      );

  int offerOf(Program program) =>
      last(program, WlDataDevice.iface, 51, 0).single! as int;

  test('what one program lets go of over another goes there', () {
    final from = open('from'), to = open('to');
    final [a, b] = compositor.windows;
    a
      ..pointerMove(10, 10)
      ..pointerButton(0x110, pressed: true);
    startDrag(from);
    expect(from.count(41, 1), 1, reason: 'the pointer left it');

    final drag = a.drag!..move(b, 20, 30);
    final offer = offerOf(to);
    expect(last(to, WlDataOffer.iface, offer, 0), ['image/png']);
    expect(last(to, WlDataOffer.iface, offer, 1), [1 | 2]);
    final [_, surface, x, y, entered] = last(to, WlDataDevice.iface, 51, 1);
    expect([surface, x, y, entered], [6, 20.0, 30.0, offer]);
    expect(from.count(51, 1), 0);

    // It would rather move it, and takes it.
    to
      ..request(offer, WlDataOffer.iface, 4, [1 | 2, 2])
      ..request(offer, WlDataOffer.iface, 0, [0, 'image/png']);
    expect(last(to, WlDataOffer.iface, offer, 2), [2]);
    expect(last(from, WlDataSource.iface, 60, 5), [2]);
    expect(last(from, WlDataSource.iface, 60, 0), ['image/png']);
    drag.move(b, 25, 30);
    expect(to.count(51, 3), 1, reason: 'it hears where the drag is');

    drag.drop();
    expect(a.drag, isNull);
    expect(to.count(51, 4), 1, reason: 'dropped');
    expect(from.count(60, 3), 1);
    to.request(offer, WlDataOffer.iface, 1, [
      'image/png',
      Fd(File('${dir.path}/got').openSync(mode: FileMode.write)),
    ]);
    expect(from.count(60, 1), 1, reason: 'asked to send it');
    to
      ..request(offer, WlDataOffer.iface, 3, [])
      ..request(offer, WlDataOffer.iface, 2, []);
    expect(from.count(60, 4), 1, reason: 'told that it arrived');
    expect(from.count(60, 2), 0, reason: 'not cancelled');
    expect(from.failed || to.failed, isFalse);

    // The pointer is the programs' again.
    b.pointerMove(20, 30);
    expect(to.count(41, 0), 1);
  });

  test('let go where no program takes it, it is cancelled', () {
    final from = open('from'), to = open('to');
    final [a, b] = compositor.windows;
    a
      ..pointerMove(10, 10)
      ..pointerButton(0x110, pressed: true);
    startDrag(from);
    a.drag!
      ..move(b, 20, 30)
      ..drop();
    expect(to.count(51, 4), 0);
    expect(to.count(51, 2), 1, reason: 'the drag left it');
    expect(from.count(60, 2), 1, reason: 'cancelled');
  });

  test('a drag the program takes back ends', () {
    final from = open('from'), to = open('to');
    final [a, b] = compositor.windows;
    a
      ..pointerMove(10, 10)
      ..pointerButton(0x110, pressed: true);
    startDrag(from);
    final drag = a.drag!..move(b, 20, 30);
    from.request(60, WlDataSource.iface, 1, []);
    expect(drag.ended, isTrue);
    expect(a.drag, isNull);
    expect(to.count(51, 2), 1);
  });

  test('nothing is dragged once the person let go', () {
    final from = open('from');
    final window = compositor.windows.single
      ..pointerMove(10, 10)
      ..pointerButton(0x110, pressed: true)
      ..pointerButton(0x110, pressed: false);
    startDrag(from);
    expect(window.drag, isNull);
    expect(from.count(60, 2), 1, reason: 'cancelled');
  });

  test('a finger drags too', () {
    final from = open('from', touch: true), to = open('to');
    final [a, b] = compositor.windows;
    a.touchDown(7, 10, 10);
    startDrag(from, serial: last(from, WlTouch.iface, 42, 0).first! as int);
    expect(a.drag?.finger, 7);
    a.touchMove(7, 20, 20);
    expect(from.count(42, 2), 0, reason: 'its moves are the drag\'s');
    a.drag!.move(b, 1, 1);
    expect(to.count(51, 1), 1);
  });

  testWidgets('the pointer carries it from window to window, with its '
      'picture', (t) async {
    late Program from, to;
    await t.runAsync(() async {
      from = open('from');
      to = open('to');
    });
    final [a, b] = compositor.windows;
    final overlay = OverlayEntry(
      builder: (_) => Stack(
        children: [
          for (final (i, window) in [a, b].indexed)
            Positioned(
              left: i * 300,
              top: 0,
              width: 200,
              height: 100,
              child: LinuxWindowView(window: window),
            ),
        ],
      ),
    );
    addTearDown(
      () => overlay
        ..remove()
        ..dispose(),
    );
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(initialEntries: [overlay]),
      ),
    );

    final mouse = await t.startGesture(
      const Offset(50, 50),
      kind: PointerDeviceKind.mouse,
    );
    // Surface 70 is what the program shows at the pointer.
    from.request(3, WlCompositor.iface, 0, [70]);
    startDrag(from, icon: 70);
    await mouse.moveTo(const Offset(250, 50));
    await t.pump();
    final picture = a.drag!.icon;
    final icon = find.byWidgetPredicate(
      (widget) => widget is LinuxSurfaceView && widget.surface == picture,
    );
    expect(t.getTopLeft(icon), const Offset(250, 50));
    expect(to.count(51, 1), 0, reason: 'between the windows');

    await mouse.moveTo(const Offset(320, 40));
    final [_, _, x, y, _] = last(to, WlDataDevice.iface, 51, 1);
    expect([x, y], [20.0, 40.0]);
    final offer = offerOf(to);
    to
      ..request(offer, WlDataOffer.iface, 4, [1, 1])
      ..request(offer, WlDataOffer.iface, 0, [0, 'image/png']);
    await mouse.up();
    await t.pump();
    expect(to.count(51, 4), 1, reason: 'dropped');
    expect(from.count(41, 3), 1, reason: 'the press, and no release');
    expect(icon, findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  group('files from Files', () {
    /// Shows [window] beside a file to drag.
    Future<Actions> show(WidgetTester t, LinuxWindow window) async {
      final actions = Actions();
      final surface = WindowSurface(LinuxWindowView(window: window))
        ..actions = actions;
      await t.pumpWidget(
        DesktopApp(
          localizationsDelegates: linuxAppsL10nDelegates,
          home: Align(
            alignment: Alignment.topLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Draggable<DraggedFiles>(
                  data: _Dragged(['/sd/a b.txt', '/sd/é']),
                  dragAnchorStrategy: pointerDragAnchorStrategy,
                  feedback: SizedBox(width: 10, height: 10),
                  child: ColoredBox(
                    color: Color(0xff000000),
                    child: SizedBox(width: 100, height: 100),
                  ),
                ),
                SizedBox(
                  width: 200,
                  height: 100,
                  child: WindowSurfaceScope(
                    surface: surface,
                    child: surface.content,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await t.pump();
      return actions;
    }

    Future<TestGesture> drag(WidgetTester t) async {
      final mouse = await t.startGesture(
        const Offset(50, 50),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveTo(const Offset(90, 50));
      await mouse.moveTo(const Offset(120, 40));
      await t.pump();
      return mouse;
    }

    testWidgets('go to the program they are dropped on', (t) async {
      late Program to;
      await t.runAsync(() async => to = open('to'));
      compositor.pathFor = (path) => path.replaceFirst('/sd', '/root/Shared');
      final window = compositor.windows.single;
      final actions = await show(t, window);
      final mouse = await drag(t);
      final offer = offerOf(to);
      expect(last(to, WlDataOffer.iface, offer, 0), ['text/uri-list']);
      expect(last(to, WlDataOffer.iface, offer, 1), [1], reason: 'a copy');
      final [_, _, x, y, _] = last(to, WlDataDevice.iface, 51, 1);
      expect([x, y], [20.0, 40.0]);
      to
        ..request(offer, WlDataOffer.iface, 4, [1, 1])
        ..request(offer, WlDataOffer.iface, 0, [0, 'text/uri-list']);
      await mouse.moveTo(const Offset(130, 40));
      await mouse.up();
      await t.pump();
      expect(to.count(51, 4), 1, reason: 'dropped');
      expect(window.drag, isNull);
      expect(actions.asked, ['activate']);

      final got = File('${dir.path}/got');
      await t.runAsync(() async {
        to.request(offer, WlDataOffer.iface, 1, [
          'text/uri-list',
          Fd(got.openSync(mode: FileMode.write)),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      expect(
        got.readAsStringSync(),
        'file:///root/Shared/a%20b.txt\r\nfile:///root/Shared/%C3%A9\r\n',
      );
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('that go elsewhere leave it', (t) async {
      late Program to;
      await t.runAsync(() async => to = open('to'));
      compositor.pathFor = (path) => path;
      await show(t, compositor.windows.single);
      final mouse = await drag(t);
      await mouse.moveTo(const Offset(400, 300));
      await t.pump();
      expect(to.count(51, 2), 1);
      expect(compositor.windows.single.drag, isNull);
      // And come back.
      await mouse.moveTo(const Offset(120, 40));
      expect(to.count(51, 1), 2);
      // The window goes while they are over it.
      await t.pumpWidget(const SizedBox());
      expect(compositor.windows.single.drag, isNull);
      await mouse.up();
    });

    testWidgets('that Debian can\'t see say so', (t) async {
      late Program to;
      await t.runAsync(() async => to = open('to'));
      await show(t, compositor.windows.single);
      final mouse = await drag(t);
      const message =
          "Debian doesn't have this folder. Turn it on in Settings → Linux.";
      expect(find.text(message), findsOneWidget);
      await mouse.up();
      await t.pump();
      expect(find.text(message), findsNothing);
      expect(to.count(51, 1), 0);
      await t.pumpWidget(const SizedBox());
    });
  });
}

class _Dragged extends DraggedFiles {
  const _Dragged(this.paths) : super(const []);

  @override
  final List<String> paths;
}

/// Records what a window's content asked of it.
class Actions implements WindowActions {
  final asked = <String>[];

  @override
  void activate() => asked.add('activate');

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
