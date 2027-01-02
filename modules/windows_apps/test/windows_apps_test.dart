import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';

import 'fakes.dart';

void main() {
  late FakeEngine engine;
  late WindowsSession session;
  late WindowsApps apps;
  late DesktopController controller;
  late List<String> pages;

  setUp(() {
    engine = FakeEngine();
    session = WindowsSession(engine);
    pages = [];
    apps = WindowsApps(
      session,
      installed: () => true,
      drives: WindowsDrives(() => const [WindowsDrive('/phone', 'Phone')]),
      openPage: (page) async {
        pages.add('$page');
        return true;
      },
    );
    controller = DesktopController(apps);
    apps.attach(controller);
    controller.viewport(const Size(800, 600));
  });

  tearDown(() {
    controller.dispose();
    apps.dispose();
    session.dispose();
  });

  /// Opens the built-in [program] and lays its Otter window out.
  Future<DesktopWindow> open(WidgetTester t, BuiltInProgram program) async {
    final id = controller.open(WindowsApps.builtIn(program))!;
    await t.pump();
    final window = controller.getWindow(id)!;
    window.surface!
      ..resize(const Size(400, 300), 2)
      ..setActivity(visible: true, focused: true);
    await t.pump();
    return window;
  }

  testWidgets('the on-screen keyboard takes nothing of its screen', (t) async {
    controller.viewport(const Size(800, 300), transient: true);
    final window = await open(t, BuiltInProgram.notepad);
    expect(engine.screen, (width: 1600, height: 1200, dpi: 192));
    controller.close(window.id);
    await session.stop();
  });

  testWidgets('a program fills the Otter window it was started in', (t) async {
    final window = await open(t, BuiltInProgram.notepad);
    expect(engine.screen, (width: 1600, height: 1200, dpi: 192));
    expect(engine.run.desktop.lines, [
      'z 0 0',
      'g',
      'r\tpntshell.exe\tedge\t0\tdark\talone',
      'z 0 0 0 1600 1200',
      'r\tnotepad.exe',
    ]);

    // Windows' own folder may write its name in capitals.
    engine.run.desktop.say(
      'l 5 0\tC:\\Windows\\NOTEPAD.EXE\tUntitled - Notepad',
    );
    await t.pump();
    expect(controller.windows, hasLength(1));
    expect(_title(window), 'Untitled - Notepad');
    expect(engine.run.view(5).lines, ['v 5 800 600', 'g', 'f']);

    // Nobody sees a minimized window, so Windows doesn't draw it.
    window.surface!.setActivity(visible: false, focused: false);
    expect(engine.run.view(5).lines.last, 'v 5 0 0');
    window.surface!.setActivity(visible: true, focused: true);
    expect(engine.run.view(5).lines.skip(4), ['v 5 800 600', 'f']);

    // Closing asks the program, which decides.
    controller.requestClose(window.id);
    await t.pump();
    expect(engine.run.desktop.lines.last, 'x 5');
    expect(controller.windows, hasLength(1));
    engine.run.desktop.say('- 5');
    await t.pump();
    expect(controller.windows, isEmpty);
    expect(engine.run.links.last.closed, isTrue);

    // Windows stops a while after its last window.
    expect(engine.run.stopped, isFalse);
    await t.pump(const Duration(seconds: 31));
    expect(engine.run.stopped, isTrue);
    expect(session.state, WindowsState.off);
  });

  testWidgets('a program starts with the whole desktop for a screen', (
    t,
  ) async {
    final window = await open(t, BuiltInProgram.notepad);
    List<String> screens() => [
      for (final line in engine.run.desktop.take())
        if (line.startsWith('z')) line,
    ];
    expect(screens(), ['z 0 0', 'z 0 0 0 1600 1200']);
    engine.run.desktop.say('l 5 0\tC:\\notepad.exe\tNote');
    await t.pump(const Duration(seconds: 1));
    expect(screens(), isEmpty);

    // Then menus and lists stay inside the program's window again.
    await t.pump(const Duration(seconds: 2));
    expect(screens(), ['z 0 0 0']);

    // Another one starts while the first has its window.
    final other = await open(t, BuiltInProgram.commandPrompt);
    expect(screens(), ['z 0 0 0 1600 1200']);
    controller
      ..close(other.id)
      ..close(window.id);
    await t.pump(const Duration(seconds: 3));
    expect(screens(), ['z 0 0 0']);
    await session.stop();
  });

  testWidgets('a program keeps its size while the keyboard is up', (t) async {
    final window = await open(t, BuiltInProgram.notepad);
    engine.run.desktop.say('l 5 0\tC:\\notepad.exe\tNote');
    await t.pump();
    void size(double width, double height) =>
        window.surface!.resize(Size(width, height), 2, finalSize: true);
    List<String> sizes() => [
      for (final line in engine.run.view(5).lines)
        if (line.startsWith('v')) line,
    ];
    expect(sizes(), ['v 5 800 600']);

    t.view.viewInsets = const FakeViewPadding(bottom: 100);
    addTearDown(t.view.reset);
    size(400, 200);
    await t.pump(const Duration(seconds: 1));
    expect(sizes(), hasLength(1));
    // The keyboard is away a moment before the window has its height back.
    t.view.viewInsets = FakeViewPadding.zero;
    size(400, 210);
    await t.pump(const Duration(milliseconds: 100));
    size(400, 300);
    await t.pump(const Duration(seconds: 1));
    expect(sizes(), hasLength(1));

    // Made lower by hand while the keyboard was up, it stays lower.
    t.view.viewInsets = const FakeViewPadding(bottom: 100);
    size(400, 250);
    t.view.viewInsets = FakeViewPadding.zero;
    await t.pump(const Duration(seconds: 1));
    expect(sizes().last, 'v 5 800 500');
    // Another width is somebody's wish.
    t.view.viewInsets = const FakeViewPadding(bottom: 100);
    size(300, 200);
    expect(sizes().last, 'v 5 600 400');
    await session.stop();
  });

  /// Opens the file at [path] from Files and lays its Otter window out.
  Future<DesktopWindow> openFile(WidgetTester t, String path) async {
    expect(await apps.programsFor(path).single.open(), isNull);
    final window = controller.windows.last;
    window.surface!
      ..resize(const Size(400, 300), 2)
      ..setActivity(visible: true, focused: true);
    await t.pump();
    return window;
  }

  testWidgets('a program of the phone runs from its drive', (t) async {
    final window = await openFile(t, '/phone/Download/My Setup.exe');
    expect(window.app.title, 'My Setup.exe');
    expect(
      engine.run.desktop.lines.last,
      'r\tpntshell.exe\tstart\tD:\\Download\\My Setup.exe',
    );
    // Another program's window isn't its own.
    engine.run.desktop
      ..say('l 4 0\tC:\\Windows\\notepad.exe\tReadme')
      ..say('l 5 0\tD:\\Download\\My Setup.exe\tWelcome');
    await t.pump();
    expect(controller.windows, hasLength(2));
    expect(_title(window), 'Welcome');
    await session.stop();
  });

  testWidgets('a document takes the window of the program Windows has for '
      'it', (t) async {
    final window = await openFile(t, '/phone/Docs/letter.rtf');
    expect(window.app.title, 'letter');
    await t.pumpWidget(_host(window.surface!));
    expect(find.text('Starting letter.rtf…'), findsOneWidget);
    engine.run.desktop.say('l 5 0\tC:\\Windows\\notepad.exe\tletter');
    await t.pump();
    expect(controller.windows, hasLength(1));
    expect(_title(window), 'letter');
    // Another one is no window of the same program's.
    final other = await openFile(t, '/phone/Docs/thing.odt');
    expect(other.app.id, isNot(window.app.id));
    controller.close(other.id);
    await t.pumpWidget(const SizedBox());
    await session.stop();
  });

  testWidgets('tells when Windows has no program for a document, and opens '
      'its links outside', (t) async {
    final window = await openFile(t, '/phone/Docs/letter.odt');
    await t.pumpWidget(_host(window.surface!));
    engine.run.desktop.say('s open /phone/Docs/other.odt');
    await t.pump();
    expect(find.textContaining('no program'), findsNothing);
    engine.run.desktop.say('s open /phone/Docs/letter.odt');
    await t.pump();
    expect(find.textContaining('no program for letter.odt'), findsOneWidget);
    expect(pages, isEmpty);

    engine.run.desktop
      ..say('s open https://example.com/a?b=c d')
      ..say('s open file:///etc/hosts');
    expect(pages, ['https://example.com/a?b=c%20d']);
    await t.pumpWidget(const SizedBox());
    await session.stop();
  });

  test('a name Windows can\'t have is told', () async {
    final program = apps.programsFor('/phone/a:b.txt').single;
    expect(await program.open(), contains('Rename it'));
    expect(controller.windows, isEmpty);
  });

  test('the device\'s storage is drive D, and cards follow', () {
    var drives = const [WindowsDrive('/storage/emulated/0', 'This phone')];
    final given = WindowsDrives(() => drives);
    expect(given.pathOf('/storage/emulated/0/a.exe'), r'D:\a.exe');
    expect(given.take(), ['--drive', 'D=/storage/emulated/0=This phone']);
    drives = const [
      WindowsDrive('/storage/emulated/0', 'This phone'),
      WindowsDrive('/storage/1234-5678', 'Card'),
      WindowsDrive('/odd=name', 'Left out'),
    ];
    // The Windows that runs doesn't have the card yet.
    expect(
      given.pathOf('/storage/1234-5678/b/c.txt'),
      r'Z:\storage\1234-5678\b\c.txt',
    );
    expect(given.take(), [
      '--drive', 'D=/storage/emulated/0=This phone', //
      '--drive', 'E=/storage/1234-5678=Card',
    ]);
    expect(given.pathOf('/storage/1234-5678/b/c.txt'), r'E:\b\c.txt');
    expect(given.pathOf('/storage/emulated/01/x'), r'Z:\storage\emulated\01\x');
    for (final name in ['a\tb', 'a\nb', 'a"b', 'a:b', 'a.', 'a ', r'a\b']) {
      expect(given.pathOf('/storage/emulated/0/$name'), isNull, reason: name);
    }
  });

  testWidgets('tells when a game holds the mouse', (t) async {
    final window = await open(t, BuiltInProgram.notepad);
    engine.run.desktop.say('l 5 0\tC:\\notepad.exe\tNote');
    await t.pump();
    expect(apps.mouseHeld.value, isFalse);
    engine.run.view(5).say('m 1');
    expect(apps.mouseHeld.value, isTrue);
    // In another window the mouse is the person's again.
    window.surface!.setActivity(visible: true, focused: false);
    expect(apps.mouseHeld.value, isFalse);
    window.surface!.setActivity(visible: true, focused: true);
    expect(apps.mouseHeld.value, isTrue);
    engine.run.view(5).say('m 0');
    expect(apps.mouseHeld.value, isFalse);
    await session.stop();
  });

  testWidgets('another program\'s window doesn\'t take its place', (t) async {
    await open(t, BuiltInProgram.notepad);
    engine.run.desktop.say('l 1 0\tC:\\other.exe\tOther');
    await t.pump(const Duration(milliseconds: 100));
    expect(controller.windows, hasLength(1), reason: 'it waits a moment');
    engine.run.desktop.say('l 2 0\tC:\\notepad.exe\tNote');
    await t.pump(WindowsApps.claim);
    await t.pump();
    expect(controller.windows.map(_title), unorderedEquals(['Note', 'Other']));
    // The icon of a program that isn't listed comes from its window.
    final other = controller.windows.firstWhere((w) => _title(w) == 'Other');
    expect(apps.iconOf(other.app.id), isNull);
    engine.run.desktop.say('o 1 1 ff000000');
    expect(apps.iconOf(other.app.id)!.size, 1);
    await session.stop();
    await t.pump();
    expect(controller.windows, isEmpty);
  });

  testWidgets('a listed program keeps to its own window', (t) async {
    // File Explorer would end without Windows' shell, so that opens it.
    final explorer = await open(t, BuiltInProgram.explorer);
    expect(
      engine.run.desktop.lines.last,
      'r\tpntshell.exe\tstart\tC:\\Windows\\explorer.exe',
    );
    final notepad = await open(t, BuiltInProgram.notepad);
    engine.run.desktop.say('l 1 0\tC:\\notepad.exe\tNote');
    await t.pump();
    expect(_title(notepad), 'Note');
    // Its second window isn't the one File Explorer still has to open.
    engine.run.desktop.say('l 2 0\tC:\\notepad.exe\tSecond');
    await t.pump(WindowsApps.claim);
    await t.pump();
    expect(controller.windows, hasLength(3));
    expect(_title(explorer), isNot('Second'));
    engine.run.desktop.say('l 3 0\tC:\\Windows\\explorer.exe\tHome');
    await t.pump();
    expect(controller.windows, hasLength(3));
    expect(_title(explorer), 'Home');
    await session.stop();
  });

  testWidgets('a program that shows its window through another', (t) async {
    final window = await open(t, BuiltInProgram.commandPrompt);
    // Without Windows' shell it would have no console to show.
    expect(
      engine.run.desktop.lines.last,
      'r\tpntshell.exe\tstart\tC:\\Windows\\System32\\cmd.exe',
    );
    engine.run.desktop.say('l 3 0\tC:\\conhost.exe\tC:\\cmd.exe');
    await t.pump(WindowsApps.claim);
    expect(controller.windows.single.id, window.id);
    expect(_title(window), r'C:\cmd.exe');
    await session.stop();
  });

  testWidgets('the window in front gets the keyboard back', (t) async {
    final window = await open(t, BuiltInProgram.notepad);
    engine.run.desktop.say('l 5 0\tC:\\notepad.exe\tNote');
    await t.pump();
    final view = engine.run.view(5);
    expect(view.lines, ['v 5 800 600', 'g', 'f']);
    // Windows' shell starts, and takes the keyboard for itself.
    engine.run.desktop.say('h 1');
    expect(view.lines.last, 'f');
    final before = view.lines.length;
    await t.pump(const Duration(seconds: 1));
    expect(view.lines, hasLength(before + 1));
    // Not while the person is elsewhere.
    window.surface!.setActivity(visible: true, focused: false);
    await t.pump(const Duration(seconds: 6));
    expect(view.lines, hasLength(before + 1));
    await session.stop();
  });

  testWidgets('each window has one title bar', (t) async {
    final window = await open(t, BuiltInProgram.notepad);
    final surface = window.surface!;
    final actions = _Actions();
    surface.actions = actions;
    engine.run.desktop.say('l 5 0\tC:\\notepad.exe\tNote');
    await t.pump();
    final view = engine.run.view(5);

    // Windows' isn't in the picture, and Otter's shows. A dialog has just
    // one size, given in the screen's pixels.
    view.say('b 1 640 480 100');
    expect(surface.frameless.value, isFalse);
    expect(surface.fixedSize.value, const Size(320, 240));

    // One made for screens with larger pixels is meant to be larger.
    // Where the desk is too narrow for that, no gap is left below it.
    surface.resize(const Size(400, 300), 2);
    view.say('b 1 640 480 150');
    expect(surface.fixedSize.value, const Size(480, 300));
    surface.resize(const Size(480, 300), 2);
    await t.pump(const Duration(seconds: 1));
    expect(surface.fixedSize.value, const Size(480, 360));

    // The program's own has its tabs, so Otter's goes.
    view.say('b 2 0 0 100');
    expect(surface.frameless.value, isTrue);
    expect(surface.fixedSize.value, isNull);

    // Dragged, it moves the Otter window, and Windows' press is over.
    final shown = session.windows.single;
    view.take();
    shown.point(50, 9, 1);
    view.say('r 1');
    shown
      ..point(60, 9, 1)
      ..point(70, 9, 0)
      ..point(80, 9, 0);
    expect(actions.calls, ['move']);
    expect(view.take(), ['m 50 9 1', 'm 50 9 0', 'm 80 9 0']);

    // Its button maximizes, and the next time brings back.
    view.say('r 2');
    surface.onPlacement!(Placement.maximized);
    view.say('r 2');
    expect(actions.calls.skip(1), ['maximize true', 'maximize false']);

    await session.stop();
  });

  testWidgets('says when no window comes and when Windows ended', (t) async {
    final window = await open(t, BuiltInProgram.notepad);
    await t.pumpWidget(_host(window.surface!));
    expect(find.text('Starting Notepad…'), findsOneWidget);
    await t.pump(WindowsApps.firstPatience);
    expect(find.textContaining('hasn\'t opened a window'), findsOneWidget);
    engine.run.crash();
    await t.pump();
    await t.pump();
    expect(find.textContaining('Windows stopped'), findsOneWidget);
    expect(session.lost, isTrue);

    // The next program starts Windows again.
    controller.close(window.id);
    await open(t, BuiltInProgram.notepad);
    expect(engine.runs, hasLength(2));
    expect(engine.run.desktop.lines.last, 'r\tnotepad.exe');
    controller.close(controller.windows.single.id);
    await session.stop();
  });

  testWidgets('a program that can\'t start tells which file is missing', (
    t,
  ) async {
    final window = await open(t, BuiltInProgram.notepad);
    await t.pumpWidget(_host(window.surface!));
    engine.run.desktop.say('s missing helper.dll\tNOTEPAD.EXE');
    engine.run.desktop.say('s missing second.dll\tNOTEPAD.EXE');
    await t.pump();
    expect(
      find.textContaining('Notepad can\'t start: Windows has no helper.dll.'),
      findsOneWidget,
    );
    // It isn't said again once the program would be late.
    await t.pump(WindowsApps.firstPatience);
    expect(find.textContaining('helper.dll'), findsOneWidget);
    // It may open all the same.
    engine.run.desktop.say('l 5 0\tC:\\notepad.exe\tNote');
    await t.pump();
    expect(find.byType(WindowsWindowView), findsOneWidget);
    // And then a part of it that doesn't load isn't Otter's matter.
    engine.run.desktop.say('s missing plugin.dll\tNOTEPAD.EXE');
    await t.pump();
    expect(controller.windows, hasLength(1));
    expect(find.byType(WindowsWindowView), findsOneWidget);
    await session.stop();
  });

  testWidgets('a program started in Windows tells it in a window', (t) async {
    final notepad = await open(t, BuiltInProgram.notepad);
    engine.run.desktop.say('l 5 0\tC:\\notepad.exe\tNote');
    await t.pump();
    engine.run.desktop.say('s missing helper.dll\tTool.exe');
    engine.run.desktop.say('s missing helper.dll\tTool.exe');
    await t.pump();
    expect(controller.windows, hasLength(2));
    final told = controller.windows.firstWhere((w) => w.id != notepad.id);
    await t.pumpWidget(_host(told.surface!));
    expect(
      find.textContaining('Tool.exe can\'t start: Windows has no helper.dll.'),
      findsOneWidget,
    );
    controller.requestClose(told.id);
    await t.pump();
    expect(controller.windows.single.id, notepad.id);
    // The next try tells it again.
    engine.run.desktop.say('s missing helper.dll\tTool.exe');
    await t.pump();
    expect(controller.windows, hasLength(2));
    // Once it starts, that window is the program's.
    final again = controller.windows.firstWhere((w) => w.id != notepad.id);
    engine.run.desktop.say('l 6 0\tC:\\Tool.exe\tTools');
    await t.pump();
    expect(controller.windows, hasLength(2));
    expect(_title(again), 'Tools');
    engine.run.desktop.say('- 6');
    await t.pump();
    expect(controller.windows.single.id, notepad.id);
    await session.stop();
  });

  testWidgets('a program\'s window tells that Windows stopped', (t) async {
    final window = await open(t, BuiltInProgram.notepad);
    engine.run.desktop.say('l 5 0\tC:\\notepad.exe\tNote');
    await t.pumpWidget(_host(window.surface!));
    expect(find.byType(WindowsWindowView), findsOneWidget);
    engine.run.crash();
    await t.pump();
    await t.pump();
    // It would otherwise be gone, with what was in it, without a word.
    expect(controller.windows.single.id, window.id);
    expect(find.byType(WindowsWindowView), findsNothing);
    expect(find.textContaining('Windows stopped'), findsOneWidget);
    // There is no program left to ask.
    controller.requestClose(window.id);
    await t.pump();
    expect(controller.windows, isEmpty);
  });

  testWidgets('an engine that can\'t start is told', (t) async {
    engine.broken = const ProcessException('engine', []);
    final window = await open(t, BuiltInProgram.notepad);
    await t.pumpWidget(_host(window.surface!));
    expect(find.textContaining('Windows stopped'), findsOneWidget);
  });

  testWidgets('what is copied in Windows goes to the device', (t) async {
    final copied = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final window = await open(t, BuiltInProgram.notepad);
    engine.run.desktop.say(r'p one\ntwo');
    await t.pump();
    expect(copied, [
      {'text': 'one\ntwo'},
    ]);
    controller.close(window.id);
    await session.stop();
  });

  testWidgets('a program that was just installed is listed', (t) async {
    final folder = Directory.systemTemp.createTempSync('otter_programs');
    addTearDown(() => folder.deleteSync(recursive: true));
    final list = File('${folder.path}/programs')
      ..writeAsStringSync('1\nC:\\P.lnk\tC:\\paint.exe\tPaint\t\n');
    final programs = WindowsPrograms(list.path);
    addTearDown(programs.dispose);
    await t.runAsync(programs.load);
    final session = WindowsSession(engine, programs: programs);
    addTearDown(session.dispose);
    await session.open('notepad.exe');
    await t.pump();
    const listing = 'r\tpntshell.exe\tprograms';
    final desktop = engine.run.desktop;

    // A program from the list installs nothing.
    desktop
      ..say('l 5 0\tC:\\PAINT.EXE\tPaint')
      ..say('- 5');
    await t.pump(const Duration(seconds: 3));
    expect(desktop.lines, isNot(contains(listing)));

    // An installer may close one window after another.
    desktop
      ..say('l 6 0\tC:\\setup.exe\tWelcome')
      ..say('- 6');
    await t.pump(const Duration(seconds: 1));
    desktop
      ..say('l 7 0\tC:\\setup.exe\tDone')
      ..say('- 7');
    await t.pump(const Duration(seconds: 1));
    expect(desktop.lines, isNot(contains(listing)));
    await t.pump(const Duration(seconds: 1));
    expect(desktop.lines.where((line) => line == listing), hasLength(1));
    await session.stop();
  });

  testWidgets('a game that Steam starts gets its own window', (t) async {
    final folder = Directory.systemTemp.createTempSync('otter_programs');
    addTearDown(() => folder.deleteSync(recursive: true));
    const steam = r'C:\Program Files (x86)\Steam';
    final list = File('${folder.path}/programs')
      ..writeAsStringSync(
        '1\n'
        'C:\\Half.url\t$steam\\steamapps\\common\\Half\\\tHalf\t0 \t0\n'
        'C:\\Steam.lnk\t$steam\\steam.exe\tSteam\t0 \t0\n',
      );
    final programs = WindowsPrograms(list.path);
    addTearDown(programs.dispose);
    await t.runAsync(programs.load);
    final session = WindowsSession(engine, programs: programs);
    addTearDown(session.dispose);
    final apps = WindowsApps(session, installed: () => true);
    addTearDown(apps.dispose);
    final controller = DesktopController(apps);
    addTearDown(controller.dispose);
    apps.attach(controller);
    controller.viewport(const Size(800, 600));

    final app = apps.applications.singleWhere((app) => app.title == 'Half');
    final id = controller.open(app.id)!;
    await t.pump();
    final window = controller.getWindow(id)!;
    window.surface!
      ..resize(const Size(400, 300), 2)
      ..setActivity(visible: true, focused: true);
    await t.pump();
    final desktop = engine.run.desktop;
    expect(desktop.lines, contains('r\tpntshell.exe\tstart\tC:\\Half.url'));

    // Steam comes first, and shows itself through another program, too.
    desktop
      ..say('l 5 0\t$steam\\steam.exe\tUpdating')
      ..say('l 6 0\t$steam\\bin\\steamwebhelper.exe\tSign in');
    await t.pump(WindowsApps.claim);
    await t.pump();
    expect(controller.windows, hasLength(3));
    expect(window.surface!.title.value, isNot('Sign in'));

    desktop.say(
      'l 7 0\t${steam.toLowerCase()}\\steamapps\\common\\half\\bin\\hl.exe'
      '\tHalf: Episode 1',
    );
    await t.pump();
    expect(controller.windows, hasLength(3));
    expect(window.surface!.title.value, 'Half: Episode 1');
    expect(window.surface!.titled, isTrue, reason: 'in the title bar');

    expect(programs.has('$steam\\steamapps\\common\\Half\\hl.exe'), isTrue);
    expect(programs.has('$steam\\steamapps\\common\\Portal\\p.exe'), isFalse);
    await session.stop();
  });

  testWidgets("a program's helpers belong to it", (t) async {
    final folder = Directory.systemTemp.createTempSync('otter_programs');
    addTearDown(() => folder.deleteSync(recursive: true));
    const steam = r'C:\Program Files (x86)\Steam';
    const office = r'C:\Program Files\Office';
    final list = File('${folder.path}/programs')
      ..writeAsStringSync(
        '1\n'
        'C:\\Steam.lnk\t$steam\\steam.exe\tSteam\t0 \t0\n'
        'C:\\Writer.lnk\t$office\\writer.exe\tWriter\t0 \t0\n'
        'C:\\Calc.lnk\t$office\\calc.exe\tCalc\t0 \t0\n'
        'C:\\Paint.lnk\tC:\\Windows\\System32\\mspaint.exe\tPaint\t0 \t0\n',
      );
    final programs = WindowsPrograms(list.path);
    addTearDown(programs.dispose);
    await t.runAsync(programs.load);
    final session = WindowsSession(engine, programs: programs);
    addTearDown(session.dispose);
    final apps = WindowsApps(session, installed: () => true);
    addTearDown(apps.dispose);
    final controller = DesktopController(apps);
    addTearDown(controller.dispose);
    apps.attach(controller);
    controller.viewport(const Size(800, 600));

    AppId idOf(String title) =>
        apps.applications.singleWhere((app) => app.title == title).id;
    final id = controller.open(idOf('Steam'))!;
    await t.pump();
    controller.getWindow(id)!.surface!
      ..resize(const Size(400, 300), 2)
      ..setActivity(visible: true, focused: true);
    await t.pump();
    final desktop = engine.run.desktop
      ..say('l 5 0\t$steam\\bin\\cef\\steamwebhelper.exe\tSteam')
      ..say('l 6 0\t$steam\\bin\\cef\\steamwebhelper.exe\tFriends');
    await t.pump();
    expect(controller.windows.map((w) => w.app.id), [
      idOf('Steam'),
      idOf('Steam'),
    ]);

    // A game that isn't listed, a program that could be of either, and one
    // of Windows are on their own.
    desktop
      ..say('l 7 0\t$steam\\steamapps\\common\\Portal\\p.exe\tPortal')
      ..say('l 8 0\t$office\\office.bin\tDocument')
      ..say('l 9 0\tC:\\Windows\\System32\\calculator.exe\tCalculator');
    await t.pump();
    expect(controller.windows.map((w) => w.app.id.value).skip(2), [
      'windows:?p.exe',
      'windows:?office.bin',
      'windows:?calculator.exe',
    ]);
    await session.stop();
  });

  test('without Windows there are no programs', () {
    final none = WindowsApps(session, installed: () => false);
    expect(none.applications, isEmpty);
    none.dispose();
    expect(
      [for (final app in apps.applications) app.title],
      ['File Explorer', 'Notepad', 'Command Prompt'],
    );
  });

  test('a search finds a program by its file name too', () {
    final prompt = apps.applications.last;
    expect(prompt.keywords, ['cmd.exe']);
    expect(prompt.source, 'Windows');
  });
}

class _Actions implements WindowActions {
  final calls = <String>[];

  @override
  void beginMove() => calls.add('move');

  @override
  void beginResize(int horizontal, int vertical) => calls.add('resize');

  @override
  void activate() => calls.add('activate');

  @override
  void minimize() => calls.add('minimize');

  @override
  void maximize({bool maximized = true}) => calls.add('maximize $maximized');

  @override
  bool grow(Size content) => false;

  @override
  void showMenu() => calls.add('menu');
}

String _title(DesktopWindow window) => window.surface!.title.value;

Widget _host(WindowSurface surface) => DesktopApp(
  home: WindowSurfaceScope(surface: surface, child: surface.content),
);
