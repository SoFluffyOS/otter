import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

/// Opens a toplevel titled [title] with the app id [appId], as GTK does:
/// the app id before the first commit.
void openProgramWindow(Program program, String title, String appId) {
  program
    ..request(1, WlDisplay.iface, 1, [2])
    ..bind('wl_compositor', 6, 3)
    ..bind('xdg_wm_base', 6, 5)
    ..request(3, WlCompositor.iface, 0, [6])
    ..request(5, XdgWmBase.iface, 2, [7, 6])
    ..request(7, XdgSurface.iface, 1, [8])
    ..request(8, XdgToplevel.iface, 2, [title])
    ..request(8, XdgToplevel.iface, 3, [appId])
    ..request(6, WlSurface.iface, 6, []);
}

void main() {
  late WaylandServer server;
  late LinuxCompositor compositor;
  late LinuxPrograms programs;
  late LinuxApps apps;
  late DesktopController controller;
  late List<String> started;
  late List<Completer<int>> running;

  const foot = DesktopEntry(
    id: 'foot',
    name: 'Foot',
    names: {'vi': 'Chân'},
    command: 'foot',
    icon: '/icons/foot.png',
  );
  const editor = DesktopEntry(
    id: 'org.example.Editor',
    name: 'Editor',
    command: 'editor --new',
  );
  const zenity = DesktopEntry(
    id: 'org.gnome.Zenity',
    name: 'Zenity',
    command: 'zenity',
    icon: '/icons/zenity.png',
    listed: false,
  );

  setUp(() {
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    started = [];
    running = [];
    programs = LinuxPrograms(
      '/nowhere',
      entries: const [editor, foot, zenity],
      start: (command) {
        started.add(command);
        final done = Completer<int>();
        running.add(done);
        return done.future;
      },
    );
    apps = LinuxApps(compositor, programs: programs);
    controller = DesktopController(apps);
    apps.attach(controller);
    controller.viewport(const Size(800, 600));
  });

  tearDown(() {
    controller.dispose();
    apps.dispose();
    programs.dispose();
    server.close();
    compositor.dispose();
  });

  Future<void> show(WidgetTester t, {String language = 'en'}) async {
    await t.pumpWidget(
      DesktopApp(
        language: language,
        localizationsDelegates: linuxAppsL10nDelegates,
        home: controller.windows.single.surface!.content,
      ),
    );
  }

  test('listed programs are apps that start out of the dock', () {
    final listed = apps.applications.toList();
    expect(listed.map((a) => a.id), [
      LinuxApps.programId(editor),
      LinuxApps.programId(foot),
      LinuxApps.programId(zenity),
    ]);
    expect(listed.map((a) => a.listed), [true, true, false]);
    final app = listed[1];
    expect(app.title, 'Foot');
    expect(app.source, 'Linux');
    expect(app.keywords, contains('foot'));
    expect(app.pinnedByDefault, isFalse);
    expect(app.restorable, isFalse);
    expect(app.multiple, isTrue);
    expect(apps.iconOf(LinuxApps.programId(foot)), '/icons/foot.png');
    expect(apps.iconOf(LinuxApps.programId(editor)), isNull);
  });

  testWidgets('a file opens with a program for its type', (t) async {
    const text = DesktopEntry(
      id: 'text',
      name: 'Any text',
      command: 'text',
      types: ['text/plain'],
    );
    const paint = DesktopEntry(
      id: 'zpaint',
      name: 'Zpaint',
      command: 'zpaint --new',
      exec: 'zpaint %F --new',
      types: ['image/pcx', 'image/x-png'],
    );
    const hidden = DesktopEntry(
      id: 'hidden',
      name: 'Hidden',
      command: 'hidden',
      types: ['image/png'],
      listed: false,
    );
    final programs = LinuxPrograms(
      '/nowhere',
      entries: const [text, hidden, editor, paint],
      types: const FileTypes(
        endings: {
          'png': ['image/png'],
        },
        parents: {
          'image/png': ['text/plain'],
        },
        aliases: {'image/x-png': 'image/png'},
      ),
      start: (command) {
        started.add(command);
        return Completer<int>().future;
      },
    );
    final apps = LinuxApps(compositor, programs: programs);
    final controller = DesktopController(apps);
    addTearDown(() {
      controller.dispose();
      apps.dispose();
      programs.dispose();
    });
    apps.attach(controller);
    controller.viewport(const Size(800, 600));
    final guest = {'/phone/Docs/a b.PNG': '/root/Shared/Docs/a b.PNG'};
    compositor.pathFor = (path) => guest[path];
    final open = apps.programsFor('/phone/Docs/a b.PNG');
    expect(open.map((program) => program.label), ['Zpaint', 'Any text']);
    expect(apps.programsFor('/phone/Docs/a.what'), isEmpty);
    expect(apps.programsFor('/phone/Docs/png'), isEmpty);

    expect(await open.first.open(), isNull);
    await t.pump();
    expect(started, ["zpaint '/root/Shared/Docs/a b.PNG' --new"]);
    expect(controller.windows.single.app.title, 'Zpaint');
    // The next one starts as always.
    controller.open(LinuxApps.programId(paint));
    await t.pump();
    expect(started.last, 'zpaint --new');

    // A folder Debian doesn't have.
    final other = apps.programsFor('/elsewhere/b.png').first;
    expect(await other.open(), contains('Settings → Linux'));
    expect(started, hasLength(2));
  });

  testWidgets('a program started from the launcher fills the window that '
      'waits for it', (t) async {
    controller.open(LinuxApps.programId(foot));
    await t.pump();
    expect(started, ['foot']);
    await show(t);
    expect(find.text('Starting Foot…'), findsOneWidget);

    final program = Program(server);
    openProgramWindow(program, 'root@localhost: ~', 'foot');
    await t.pump();
    expect(controller.windows, hasLength(1), reason: 'the same window');
    final window = controller.windows.single;
    expect(window.app.id, LinuxApps.programId(foot));
    expect(window.surface!.title.value, 'root@localhost: ~');
    expect(find.byType(LinuxWindowView), findsOneWidget);

    // A second window of the program opens beside it, under its app.
    final dialog = Program(server);
    openProgramWindow(dialog, 'Settings', 'foot');
    await t.pump();
    expect(controller.windows, hasLength(2));
    expect(controller.windows.last.app.id, LinuxApps.programId(foot));
    expect(controller.windows.last.surface!.title.value, 'Settings');
    // One without a title gets the name of its file from the toolkit.
    for (final title in ['foot', '']) {
      dialog.request(8, XdgToplevel.iface, 2, [title]);
      await t.pump();
      expect(controller.windows.last.surface!.title.value, 'Foot');
    }

    // It closes when the program does.
    program.request(8, XdgToplevel.iface, 0, []);
    await t.pump();
    expect(controller.windows, hasLength(1));
  });

  testWidgets('a program that ends without a window says so, a moment '
      'later', (t) async {
    controller.open(LinuxApps.programId(editor));
    await t.pump();
    expect(started, ['editor --new']);
    await show(t, language: 'vi');
    expect(find.text('Đang mở Editor…'), findsOneWidget);
    running.single.complete(1);
    await t.pump();
    expect(find.text('Đang mở Editor…'), findsOneWidget);
    await t.pump(LinuxApps.grace);
    expect(
      find.text('Editor đã thoát mà không mở cửa sổ nào.'),
      findsOneWidget,
    );

    // Closing the waiting window closes it at once.
    controller.requestClose(controller.windows.single.id);
    await t.pump();
    expect(controller.windows, isEmpty);
  });

  testWidgets('a program that runs once and is open comes forward when '
      'started again', (t) async {
    final app = LinuxApps.programId(editor);
    controller.open(app);
    await t.pump();
    final program = Program(server);
    openProgramWindow(program, 'Draft', 'org.example.Editor');
    await t.pump();
    final first = controller.windows.single;
    controller
      ..open(LinuxApps.programId(foot))
      ..minimize(first.id)
      ..open(app);
    await t.pump();
    expect(controller.windows, hasLength(3));
    // The second hands over to the first, and ends.
    running.last.complete(0);
    await t.pump();
    await t.pump(LinuxApps.handover);
    expect(controller.windows, hasLength(2));
    expect(controller.windows.last, first);
    expect(first.minimized, isFalse);

    // Or has the first open another window.
    controller.open(app);
    await t.pump();
    running.last.complete(0);
    await t.pump();
    openProgramWindow(Program(server), 'Other', 'org.example.Editor');
    await t.pump();
    await t.pump(LinuxApps.grace);
    expect(controller.windows, hasLength(3));
    expect(controller.windows.last.surface!.title.value, 'Other');
  });

  testWidgets('a window that names no listed program fills the window '
      'waiting longest, and is known by its app id from then on', (t) async {
    controller.open(LinuxApps.programId(editor));
    await t.pump();
    openProgramWindow(Program(server), 'Editor', 'editor-bin');
    await t.pump();
    expect(controller.windows.single.app.id, LinuxApps.programId(editor));

    openProgramWindow(Program(server), 'Another', 'editor-bin');
    await t.pump();
    expect(controller.windows.last.app.id, LinuxApps.programId(editor));
  });

  testWidgets('a listed program started elsewhere opens under its app; an '
      'unlisted one gets an app of its own', (t) async {
    openProgramWindow(Program(server), 'Terminal', 'foot');
    openProgramWindow(Program(server), 'Tool', 'tool');
    await t.pump();
    expect(started, isEmpty);
    final [first, second] = controller.windows.toList();
    expect(first.app.id, LinuxApps.programId(foot));
    expect(second.app.id.value, startsWith('linux-'));
    expect(second.app.title, 'Tool');
    expect(second.app.pinnedByDefault, isFalse);
  });

  testWidgets('an unlisted program\'s window, named after the program it '
      'runs, opens under its app, with its picture; neither it nor a loose '
      'window is listed', (t) async {
    openProgramWindow(Program(server), 'Information', 'zenity');
    openProgramWindow(Program(server), 'Tool', 'tool');
    await t.pump();
    final [dialog, loose] = controller.windows.toList();
    expect(dialog.app.id, LinuxApps.programId(zenity));
    expect(dialog.app.listed, isFalse);
    expect(apps.iconOf(dialog.app.id), '/icons/zenity.png');
    expect(loose.app.listed, isFalse);
  });

  testWidgets('a program\'s dialog opens under its app, over the window it '
      'belongs to', (t) async {
    controller.viewport(const Size(1200, 800));
    final client = Program(server);
    openProgramWindow(client, 'Main', 'foot');
    await t.pump();
    final owner = controller.windows.single;
    controller.move(owner.id, const Offset(300, 200));
    // Its dialog: surface 9, toplevel 11, whose parent is toplevel 8.
    client
      ..request(3, WlCompositor.iface, 0, [9])
      ..request(5, XdgWmBase.iface, 2, [10, 9])
      ..request(10, XdgSurface.iface, 1, [11])
      ..request(11, XdgToplevel.iface, 1, [8])
      ..request(11, XdgToplevel.iface, 2, ['Save as'])
      ..request(9, WlSurface.iface, 6, []);
    await t.pump();
    final dialog = controller.windows.last;
    expect(dialog.surface!.title.value, 'Save as');
    expect(dialog.app.id, owner.app.id);
    expect(
      dialog.bounds.x + dialog.bounds.width / 2,
      owner.bounds.x + owner.bounds.width / 2,
    );
    expect(
      dialog.bounds.y + dialog.bounds.height / 2,
      owner.bounds.y + owner.bounds.height / 2,
    );

    // Pressing its window doesn't hide it.
    controller.activate(owner.id);
    expect(controller.active, owner);
    expect(controller.windows.last, dialog);
  });

  testWidgets('a modal dialog comes forward when the window it blocks is '
      'chosen; another of its windows doesn\'t', (t) async {
    final client = Program(server);
    openProgramWindow(client, 'Main', 'foot');
    void child(int surface, int xdg, int toplevel, String title) => client
      ..request(3, WlCompositor.iface, 0, [surface])
      ..request(5, XdgWmBase.iface, 2, [xdg, surface])
      ..request(xdg, XdgSurface.iface, 1, [toplevel])
      ..request(toplevel, XdgToplevel.iface, 1, [8])
      ..request(toplevel, XdgToplevel.iface, 2, [title])
      ..request(surface, WlSurface.iface, 6, []);
    child(9, 10, 11, 'Tools');
    client
      ..bind('xdg_wm_dialog_v1', 1, 40)
      ..request(40, XdgWmDialogV1.iface, 1, [41, 11]);
    await t.pump();
    final [owner, tools] = controller.windows.toList();
    controller.activate(owner.id);
    await t.pump();
    expect(controller.active, owner, reason: 'not modal');

    child(12, 13, 14, 'Save as');
    client
      ..request(40, XdgWmDialogV1.iface, 1, [42, 14])
      ..request(42, XdgDialogV1.iface, 1, []);
    await t.pump();
    final save = controller.windows.last;
    controller.activate(owner.id);
    await t.pump();
    expect(controller.active, save);
    expect(controller.windows.last, save, reason: 'in front');
    expect(tools.minimized, isFalse);

    // Answered, it no longer holds the window back.
    client.request(42, XdgDialogV1.iface, 2, []);
    controller.activate(owner.id);
    await t.pump();
    expect(controller.active, owner);

    // A second dialog object for one window is a protocol error.
    expect(
      client.events.where((e) => e.objectId == 1 && e.opcode == 0),
      isEmpty,
    );
    client.request(40, XdgWmDialogV1.iface, 1, [43, 14]);
    expect(
      client.events.where((e) => e.objectId == 1 && e.opcode == 0),
      hasLength(1),
    );
  });

  testWidgets('a window that says later whose it is goes to that program, '
      'where it is, with its dialogs', (t) async {
    final client = Program(server);
    openProgramWindow(client, 'Starting', 'office');
    client
      ..request(3, WlCompositor.iface, 0, [9])
      ..request(5, XdgWmBase.iface, 2, [10, 9])
      ..request(10, XdgSurface.iface, 1, [11])
      ..request(11, XdgToplevel.iface, 1, [8])
      ..request(11, XdgToplevel.iface, 3, ['office'])
      ..request(9, WlSurface.iface, 6, []);
    await t.pump();
    final [window, dialog] = controller.windows.toList();
    final bounds = window.bounds;
    expect(window.app.id.value, startsWith('linux-'));
    expect(dialog.surface!.title.value, 'office');

    client.request(8, XdgToplevel.iface, 3, ['org.example.Editor']);
    await t.pump();
    expect(controller.windows, [window, dialog]);
    for (final shown in [window, dialog]) {
      expect(shown.app.id, LinuxApps.programId(editor));
    }
    expect(window.bounds, bounds);
    expect(dialog.surface!.title.value, 'Editor');
    expect(apps.applications, hasLength(3), reason: 'no app of its own');

    // A name nothing listed has changes nothing.
    client.request(8, XdgToplevel.iface, 3, ['office']);
    await t.pump();
    expect(window.app.id, LinuxApps.programId(editor));

    client.request(8, XdgToplevel.iface, 0, []);
    await t.pump();
    expect(controller.windows, [dialog]);

    // The next one of that name is the program's at once.
    openProgramWindow(Program(server), 'office', 'office');
    await t.pump();
    expect(controller.windows.last.app.id, LinuxApps.programId(editor));
    expect(controller.windows.last.surface!.title.value, 'Editor');
  });

  testWidgets('a splash picture doesn\'t use up the start: the window after '
      'it is the program\'s too', (t) async {
    controller.open(LinuxApps.programId(editor));
    await t.pump();
    final splash = Program(server);
    openProgramWindow(splash, 'Loading', 'splash');
    await t.pump();
    splash.request(8, XdgToplevel.iface, 0, []);
    await t.pump();
    expect(controller.windows, isEmpty);

    openProgramWindow(Program(server), 'Draft', 'office');
    openProgramWindow(Program(server), 'Tool', 'tool');
    await t.pump();
    final [draft, tool] = controller.windows.toList();
    expect(draft.app.id, LinuxApps.programId(editor));
    expect(tool.app.id.value, startsWith('linux-'));
  });

  testWidgets('a program that ended has no more windows to come', (t) async {
    controller.open(LinuxApps.programId(editor));
    await t.pump();
    final program = Program(server);
    openProgramWindow(program, 'Draft', 'office');
    await t.pump();
    program.request(8, XdgToplevel.iface, 0, []);
    running.single.complete(0);
    await t.pump();
    openProgramWindow(Program(server), 'Tool', 'tool');
    await t.pump();
    expect(controller.windows.single.app.id.value, startsWith('linux-'));
  });

  testWidgets('a window waiting for a program closes when the program\'s own '
      'opened by another name', (t) async {
    // Writer runs, and its windows are known as `office` from then on.
    controller.open(LinuxApps.programId(editor));
    await t.pump();
    openProgramWindow(Program(server), 'Draft', 'office');
    await t.pump();
    controller.open(LinuxApps.programId(foot));
    await t.pump();
    final next = Program(server);
    openProgramWindow(next, 'Sheet', 'office');
    await t.pump();
    expect(controller.windows, hasLength(3));
    next.request(8, XdgToplevel.iface, 3, ['foot']);
    await t.pump();
    expect(controller.windows.map((w) => w.surface!.title.value), [
      'Draft',
      'Sheet',
    ]);
    expect(controller.windows.last.app.id, LinuxApps.programId(foot));
    running.last.complete(0);
    await t.pump(LinuxApps.grace);
    expect(controller.windows, hasLength(2));
  });

  testWidgets('a program\'s name follows the language', (t) async {
    await t.pumpWidget(
      DesktopApp(
        language: 'vi',
        localizationsDelegates: linuxAppsL10nDelegates,
        home: Builder(
          builder: (context) => Text(
            apps.applications
                .firstWhere((app) => app.id == LinuxApps.programId(foot))
                .title,
          ),
        ),
      ),
    );
    expect(find.text('Chân'), findsOneWidget);
  });
}
