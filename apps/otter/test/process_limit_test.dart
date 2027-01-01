import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_runtime/otter_runtime.dart';

void main() {
  test('processes are counted without Otter\'s own', () async {
    final proc = Directory.systemTemp.createTempSync('otter_proc');
    addTearDown(() => proc.deleteSync(recursive: true));
    for (final name in ['12', '340', '5001', 'self', 'meminfo']) {
      Directory('${proc.path}/$name').createSync();
    }
    expect(await countProcesses(proc.path), 2);
    expect(await countProcesses('${proc.path}/nowhere'), 0);
  });

  testWidgets('Android is asked about its limit', (t) async {
    const channel = MethodChannel('dev.sofluffy.otter/processes');
    final messenger = t.binding.defaultBinaryMessenger;
    final asked = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      return call.method == 'limited' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final limit = androidProcessLimit();
    expect(await limit.read(), isTrue);
    await limit.openOptions();
    expect(asked, ['limited', 'openOptions']);
    limit.dispose();
  });

  testWidgets('a Terminal that Android closed counts too', (t) async {
    final limit = ProcessLimit(
      read: () async => true,
      count: () async => 2,
      openOptions: () async {},
    );
    final desktop = DesktopViewModel(DesktopStorage.temporary());
    final notice = LimitNotice(limit, desktop);
    await t.pump();
    desktop.onShellEnded!(1);
    expect(limit.killed, isFalse);
    desktop.onShellEnded!(137);
    expect(limit.killed, isTrue);
    expect(
      desktop.notifications.notifications.map((item) => item.id),
      contains(LimitNotice.killedId),
    );
    notice.dispose();
    limit.dispose();
    desktop.dispose();
  });

  testWidgets('the person is told before Android closes programs, and '
      'after', (t) async {
    var limited = true, running = 2;
    final limit = ProcessLimit(
      read: () async => limited,
      count: () async => running,
      openOptions: () async {},
    );
    await t.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      OtterApp(storage: DesktopStorage.temporary(), processLimit: limit),
    );
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel(RegExp('^Notifications')).first);
    await t.pumpAndSettle();
    expect(find.text('Many programs are open'), findsNothing);
    running = 30;
    await limit.check();
    await t.pumpAndSettle();
    expect(find.text('Many programs are open'), findsOneWidget);

    limit.ended(-9);
    await t.pumpAndSettle();
    expect(find.text('Many programs are open'), findsNothing);
    expect(find.text('Android closed a Linux program'), findsOneWidget);

    // With the limit off there is nothing to tell.
    limited = false;
    await limit.check();
    await t.pumpAndSettle();
    expect(find.text('Android closed a Linux program'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
