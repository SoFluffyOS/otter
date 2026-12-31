import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_android_apps/otter_android_apps.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart' show Button;

import 'fakes.dart';

void main() {
  late FakeHelper helper;
  late AndroidLink link;

  Future<void> show(WidgetTester t, FakeHelper android) async {
    helper = android;
    link = AndroidLink();
    addTearDown(link.dispose);
    await link.start();
    final section = androidSettingsSection(link);
    await t.pumpWidget(
      DesktopApp(
        title: 'Test',
        localizationsDelegates: androidAppsL10nDelegates,
        home: ListenableBuilder(
          listenable: section.listenable!,
          builder: (context, _) => Column(
            children: [
              for (final item in section.items()) item.builder(context),
            ],
          ),
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('says how to start the helper, and when it runs', (t) async {
    await show(t, FakeHelper(connected: false));
    expect(androidSettingsSection(link).label, 'Android apps');
    expect(find.text(link.command), findsOneWidget);
    expect(
      link.command,
      'adb shell \'CLASSPATH=\$(pm path dev.example.otter | head -1 | '
      'cut -d: -f2) nohup app_process / dev.sofluffy.otter.apps.AppsHelper '
      'dev.example.otter </dev/null 2>&1 &\'',
    );

    final copied = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text']);
        }
        return null;
      },
    );
    await t.tap(find.text('Copy the command for a computer'));
    expect(copied, [link.command]);

    await helper.tell('connected', true);
    await t.pump();
    expect(find.text(link.command), findsNothing);
    expect(find.textContaining('On.'), findsOneWidget);
  });

  testWidgets('says when Android is too old', (t) async {
    await show(t, FakeHelper(connected: false, supported: false));
    expect(find.textContaining('needs Android 13 or later.'), findsOneWidget);
    expect(find.byType(Button), findsNothing);
  });

  testWidgets('has Shizuku start the helper where it can', (t) async {
    await show(t, FakeHelper(connected: false, shizuku: 'stopped'));
    helper.take();
    expect(find.textContaining('Start Shizuku, and'), findsOneWidget);
    expect(find.text(link.command), findsNothing);
    expect(find.text('Copy the command for a computer'), findsOneWidget);
    await t.tap(find.text('Open Shizuku'));
    expect(helper.take(), ['start']);

    for (final (state, text, button) in [
      ('running', 'Shizuku can start', 'Use Shizuku'),
      ('refused', 'list of apps', 'Open Shizuku'),
      ('allowed', 'isn\'t running', 'Start the helper'),
    ]) {
      await helper.tell('shizuku', state);
      await t.pump();
      expect(find.textContaining(text), findsOneWidget);
      await t.tap(find.text(button));
      expect(helper.take(), ['start']);
    }
  });
}
