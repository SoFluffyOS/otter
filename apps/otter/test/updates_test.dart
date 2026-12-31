import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/platform_updates_io.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_updates/otter_updates.dart';

void main() {
  test('Otter knows its own version', () {
    final version = RegExp(
      r'^version: (\S+)\+\d+$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())?.group(1);
    expect(otterVersion, version);
  });

  testWidgets('a notice of a new version leads to its page in Settings', (
    t,
  ) async {
    final preferences = MemoryUpdatePreferences(
      jsonEncode({
        'checked': DateTime.now().toIso8601String(),
        'release': {
          'tag_name': 'v99.0.0',
          'html_url': 'https://example.com',
          'body': '- Something new',
          'assets': <Object?>[],
        },
      }),
    );
    final updates = UpdatesViewModel(
      version: otterVersion,
      feed: GithubReleases(),
      preferences: preferences,
      openPage: (_) async => false,
    );
    // Wide enough for the bell in the dock.
    await t.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      OtterApp(storage: DesktopStorage.temporary(), updates: updates),
    );
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel(RegExp('^Notifications')).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Otter 99.0.0 is out'));
    await t.pumpAndSettle();
    expect(find.text("What's new in Otter 99.0.0"), findsOneWidget);
    expect(find.text('Something new'), findsOneWidget);
    // It was read, so it doesn't come back.
    expect(updates.news, isNull);
    expect(preferences.snapshot, contains('"known":"99.0.0"'));
    await t.pumpWidget(const SizedBox());
  });

  test('Android is given the file, and says how it went', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('dev.sofluffy.otter/updates');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Object? answer;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.arguments, {'path': '/cache/updates/Otter.apk'});
      return answer;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final file = File('/cache/updates/Otter.apk');
    for (final outcome in UpdateOutcome.values) {
      answer = outcome.name;
      expect(await const AndroidUpdateInstaller().install(file), outcome);
    }
    answer = 'something else';
    expect(
      await const AndroidUpdateInstaller().install(file),
      UpdateOutcome.failed,
    );
  });
}
