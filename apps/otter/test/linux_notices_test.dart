import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

/// Keeps what programs would hear.
class FakeNotifications extends LinuxNotifications {
  final heard = <String>[];

  @override
  void opened(int id) => heard.add('opened $id');

  @override
  void act(int id, String action) => heard.add('$action $id');

  /// Whether the program is gone.
  bool deaf = false;

  @override
  Future<void> reply(int id, String text) async {
    if (deaf) throw StateError('gone');
    heard.add('reply $id $text');
  }

  @override
  void dismissed(int id) => heard.add('dismissed $id');
}

void main() {
  testWidgets('what Linux programs tell shows in the panel, and they hear '
      'what becomes of it', (t) async {
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    final started = <String>[];
    final programs = LinuxPrograms(
      '/nowhere',
      entries: const [
        DesktopEntry(id: 'org.example.Mail', name: 'Post', command: 'mail'),
      ],
      start: (command) async {
        started.add(command);
        return 0;
      },
    );
    final apps = LinuxApps(compositor, programs: programs);
    final notifications = FakeNotifications();
    addTearDown(() {
      apps.dispose();
      programs.dispose();
      server.close();
      compositor.dispose();
    });
    await t.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      OtterApp(
        storage: DesktopStorage.temporary(),
        linuxApps: apps,
        linuxNotifications: notifications,
      ),
    );
    await t.pumpAndSettle();

    void show(
      int id,
      String title, {
      String? entry,
      String program = '',
      String? reply,
    }) => notifications.onShow!(
      LinuxNotice(
        id: id,
        program: program,
        entry: entry,
        title: title,
        body: 'Body $id',
        actions: const [('undo', 'Undo')],
        reply: reply,
      ),
    );
    show(1, 'From mail', entry: 'org.example.mail', program: 'mailer');
    show(2, 'From a script', program: 'Backup');
    show(3, 'From nobody');
    show(4, 'Taken back');
    notifications.onGone!(4);
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel(RegExp('^Notifications')).first);
    await t.pumpAndSettle();
    expect(find.text('Post'), findsOneWidget, reason: 'its name in Otter');
    expect(find.text('Backup'), findsOneWidget);
    expect(find.text('Linux'), findsOneWidget);
    expect(find.text('Body 2'), findsOneWidget);
    expect(find.text('Taken back'), findsNothing);
    expect(notifications.heard, isEmpty);

    // Newest first: the second button is the script's.
    await t.tap(find.text('Undo').at(1));
    await t.pumpAndSettle();
    expect(find.text('From a script'), findsNothing);
    expect(notifications.heard, ['undo 2', 'dismissed 2']);

    notifications.heard.clear();
    await t.tap(find.text('From mail'));
    await t.pumpAndSettle();
    expect(notifications.heard, ['opened 1', 'dismissed 1']);
    expect(started, ['mail'], reason: 'its program comes forward');

    // Answering a chat, whose program can't hear it at first.
    show(5, 'Lan', program: 'Chat', reply: 'Write back');
    notifications
      ..heard.clear()
      ..deaf = true;
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel(RegExp('^Notifications')).first);
    await t.pumpAndSettle();
    expect(find.text('Write back'), findsOneWidget);
    final field = find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Reply to Chat',
      ),
      matching: find.byType(EditableText),
    );
    await t.enterText(field, 'On my way');
    await t.pumpAndSettle();
    await t.tap(find.text('Send'));
    await t.pumpAndSettle();
    expect(find.text('On my way'), findsOneWidget, reason: 'to send again');
    expect(notifications.heard, isEmpty);
    notifications.deaf = false;
    await t.tap(find.text('Send'));
    await t.pumpAndSettle();
    expect(find.text('On my way'), findsNothing);
    expect(find.text('Lan'), findsNothing);
    expect(notifications.heard, ['reply 5 On my way', 'dismissed 5']);

    await t.pumpWidget(const SizedBox());
    expect(notifications.onShow, isNull);
  });
}
