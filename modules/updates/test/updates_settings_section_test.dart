import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_updates/otter_updates.dart';

import 'fakes.dart';

class _NoApps implements ApplicationProvider {
  @override
  Iterable<Application> get applications => const [];

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async =>
      WindowSurface(const SizedBox());
}

void main() {
  late FakeFeed feed;
  late List<Uri> opened;

  Future<UpdatesViewModel> show(
    WidgetTester t, {
    UpdateInstaller? installer,
    String language = 'en',
  }) async {
    feed = FakeFeed();
    opened = [];
    final model = UpdatesViewModel(
      version: '0.2.0',
      feed: feed,
      preferences: MemoryUpdatePreferences(),
      openPage: (page) async {
        opened.add(page);
        return true;
      },
      installer: installer,
      folder: () async => Directory('nowhere'),
    );
    final controller = DesktopController(_NoApps());
    final preferences = DesktopPreferences();
    final route = SettingsRoute()..show(updatesPageId);
    addTearDown(() {
      model.dispose();
      controller.dispose();
      preferences.dispose();
      route.dispose();
    });
    await t.pumpWidget(
      DesktopApp(
        language: language,
        localizationsDelegates: updatesL10nDelegates,
        home: DesktopSettings(
          controller: controller,
          preferences: preferences,
          sections: [updatesSettingsSection(model)],
          route: route,
        ),
      ),
    );
    await t.pumpAndSettle();
    return model;
  }

  testWidgets('tells of a new version and what is in it', (t) async {
    final model = await show(t, installer: FakeInstaller());
    expect(find.text('You have Otter 0.2.0.'), findsOneWidget);
    expect(find.textContaining('GitHub sees your internet address'), findsOne);

    await t.tap(find.text('Check now'));
    await t.pumpAndSettle();
    expect(find.textContaining('Otter 0.3.0 is out.'), findsOneWidget);
    expect(find.textContaining('closes Otter and everything'), findsOneWidget);
    expect(find.text('Install'), findsOneWidget);
    expect(find.text("What's new in Otter 0.3.0"), findsOneWidget);
    expect(find.text('Added'), findsOneWidget);
    expect(find.text('Updates: Otter installs them.'), findsOneWidget);

    await t.tap(find.text('Check for updates'));
    await t.pumpAndSettle();
    expect(model.checks, isFalse);

    feed.newest = release('0.3.0', files: const {});
    await model.check();
    await t.pumpAndSettle();
    await t.tap(find.text('Install'));
    await t.pumpAndSettle();
    expect(find.textContaining('no file for this device'), findsOneWidget);
    await t.tap(find.text('Download page'));
    expect(opened, [Uri.parse('https://example.com/v0.3.0')]);
  });

  testWidgets('leads to the download page where Otter is a folder', (t) async {
    final model = await show(t);
    await model.check();
    await t.pumpAndSettle();
    expect(find.text('Install'), findsNothing);
    expect(find.textContaining('closes Otter'), findsNothing);
    await t.tap(find.text('Download page'));
    expect(opened, [Uri.parse('https://example.com/v0.3.0')]);
  });

  testWidgets('says when GitHub is out of reach, in Vietnamese too', (t) async {
    final model = await show(t, language: 'vi');
    expect(find.text('Cập nhật'), findsWidgets);
    feed.offline = true;
    await model.check();
    await t.pumpAndSettle();
    expect(find.textContaining('Không kết nối được GitHub'), findsOneWidget);
    feed.offline = false;
    await t.tap(find.text('Thử lại'));
    await t.pumpAndSettle();
    expect(find.text('Có gì mới trong Otter 0.3.0'), findsOneWidget);
  });

  test('reads the notes of a release as the changelog writes them', () {
    final lines = readNotes(
      'One more thing.\n\n### Added\n\n'
      '- **Search**: `dep lao` finds [it](https://example.com).\n',
    );
    expect(
      [
        for (final line in lines)
          (
            line.heading,
            line.bullet,
            [for (final p in line.parts) (p.text, p.strong)],
          ).toString(),
      ],
      [
        '(false, false, [(One more thing., false)])',
        '(true, false, [(Added, false)])',
        '(false, true, [(Search, true), (: dep lao finds it., false)])',
      ],
    );
  });
}
