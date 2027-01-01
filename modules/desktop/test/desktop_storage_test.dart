import 'dart:async';
import 'dart:convert';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_desktop/otter_desktop.dart';

class StorageFixture implements PreferencesBackend {
  final values = <String, Object?>{};
  final requested = <String>{};
  final log = <(String, String)>[];
  bool denyRead = false;
  bool denyWrite = false;
  int active = 0;
  int peak = 0;
  Completer<void>? barrier;

  @override
  Future<Map<String, Object?>> read(Set<String> keys) async {
    requested.addAll(keys);
    if (denyRead) {
      throw StateError('Unavailable');
    }

    return {for (final key in keys) key: values[key]};
  }

  @override
  Future<void> write(String key, String value) async {
    if (denyWrite) {
      throw StateError('Unavailable');
    }

    active++;
    if (active > peak) {
      peak = active;
    }

    log.add((key, value));
    await barrier?.future;
    values[key] = value;
    active--;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const prefsKey = DesktopStorage.preferencesKey;
  const layoutKey = DesktopStorage.layoutKey;

  test(
    'reads a fixed allowlist, tolerates invalid data and never writes on load',
    () async {
      final fixture = StorageFixture()
        ..values.addAll({'private': 'ignored', prefsKey: 3, layoutKey: '{bad'});
      final store = await DesktopStorage.open(fixture);
      addTearDown(store.dispose);
      expect(fixture.requested, {
        prefsKey,
        layoutKey,
        'desktop.layout.session',
        'desktop.layout.folders',
        'desktop.layout.open_files',
        DesktopStorage.filesKey,
      });
      expect(store.preferences, isNull);
      expect(LayoutRecord.decode(store.read()), isEmpty);
      expect(fixture.log, isEmpty);
    },
  );

  test(
    'writes only validated layout metadata and display preferences',
    () async {
      final fixture = StorageFixture();
      final store = await DesktopStorage.open(fixture);
      final preferences = DesktopPreferences()
        ..dark = false
        ..restoreOnStart = true;
      addTearDown(store.dispose);
      addTearDown(preferences.dispose);
      store.savePreferences(preferences);
      store.write(
        jsonEncode({
          'version': 1,
          'windows': [
            {
              'app': 'notes',
              'mode': 'floating',
              'minimized': false,
              'bounds': [4, 8, 450, 275],
              'text': 'draft content',
              'pid': 73,
              'credentials': 'secret',
              'resource': 'file-token',
              'native': 22,
            },
          ],
        }),
      );
      await store.flush();
      expect(fixture.values.keys, unorderedEquals([prefsKey, layoutKey]));
      final layout = fixture.values[layoutKey] as String;
      expect(LayoutRecord.decode(layout).single.app, DesktopViewModel.notes);
      for (final value in [
        'draft content',
        'pid',
        'credentials',
        'secret',
        'file-token',
        'native',
      ]) {
        expect(layout, isNot(contains(value)));
      }
      final restored = DesktopPreferences(
        snapshot: fixture.values[prefsKey] as String,
      );
      addTearDown(restored.dispose);
      expect(restored.dark, isFalse);
      expect(restored.restoreOnStart, isTrue);
    },
  );

  test(
    'slow preference writes are serialized and do not replace a newer value',
    () async {
      final fixture = StorageFixture();
      final gate = Completer<void>();
      fixture.barrier = gate;
      final store = await DesktopStorage.open(fixture);
      final prefs = DesktopPreferences();
      addTearDown(store.dispose);
      addTearDown(prefs.dispose);
      store.savePreferences(prefs);
      await Future<void>.delayed(Duration.zero);
      expect(fixture.active, 1);
      for (final color in DesktopAccent.values) {
        prefs.accent = color;
        store.savePreferences(prefs);
      }
      store.write(LayoutRecord.encode(const []));
      expect(fixture.log, hasLength(1));
      final done = store.flush();
      gate.complete();
      await done;
      expect(fixture.peak, 1);
      expect(fixture.log, hasLength(3));
      expect(fixture.values[prefsKey], prefs.encode());
      expect(fixture.values[layoutKey], store.read());
    },
  );

  test(
    'a failed read leaves the existing settings intact for the whole run',
    () async {
      final fixture = StorageFixture()
        ..values[prefsKey] = 'unread'
        ..denyRead = true;
      final store = await DesktopStorage.open(fixture);
      addTearDown(store.dispose);
      expect(store.state, StorageState.temporary);
      fixture.denyRead = false;
      final prefs = DesktopPreferences();
      addTearDown(prefs.dispose);
      store.savePreferences(prefs);
      await store.flush();
      expect(store.preferences, prefs.encode());
      expect(fixture.log, isEmpty);
      expect(fixture.values[prefsKey], 'unread');
    },
  );

  test(
    'failed writes can be retried and pending changes finish on disposal',
    () async {
      final fixture = StorageFixture()..denyWrite = true;
      final store = await DesktopStorage.open(fixture);
      final prefs = DesktopPreferences();
      addTearDown(prefs.dispose);
      final states = <StorageState>[];
      store.addListener(() => states.add(store.state));
      store.savePreferences(prefs);
      await store.flush();
      expect(store.state, StorageState.writeFailed);
      fixture.denyWrite = false;
      await store.flush();
      expect(fixture.values[prefsKey], prefs.encode());
      expect(states, [StorageState.writeFailed, StorageState.ready]);

      final gate = Completer<void>();
      fixture.barrier = gate;
      prefs.dockBehavior = DockBehavior.hide;
      store.savePreferences(prefs);
      final finish = store.flush();
      store.dispose();
      gate.complete();
      await finish;
      expect(fixture.values[prefsKey], prefs.encode());
      expect(states, hasLength(2));
    },
  );

  test('pinned folders in Files survive a fresh start; status changes do not write', () async {
    final fixture = StorageFixture();
    final first = DesktopViewModel(await DesktopStorage.open(fixture));
    final workspace = first.fileWorkspace;
    final library = workspace.sources.single;
    workspace.setStatus(library.id, const SourceStatus.disconnected());
    workspace.setStatus(library.id, const SourceStatus.ready());
    await first.storage.flush();
    expect(fixture.log, isEmpty);

    final trips = (await library.list(library.root))
        .firstWhere((entry) => entry.name == 'Trips');
    workspace.pin(FileRef(library, trips));
    await first.storage.flush();
    expect(fixture.values.keys, [DesktopStorage.filesKey]);
    first.dispose();

    final second = DesktopViewModel(await DesktopStorage.open(fixture));
    addTearDown(second.dispose);
    expect(second.fileWorkspace.isPinned(library.id, trips.id), isTrue);
  });

  testWidgets('Files comes back in the folder it had', (t) async {
    final fixture = StorageFixture();
    Future<DesktopViewModel> begin() async {
      final model = DesktopViewModel(await DesktopStorage.open(fixture));
      model.controller.viewport(const Size(1200, 800));
      model.start();
      await t.pump();
      return model;
    }

    DesktopFileBrowser browser(DesktopViewModel model) =>
        model.controller.windows
                .firstWhere((w) => w.app.id == DesktopViewModel.files)
                .surface!
                .content
            as DesktopFileBrowser;

    final first = await begin();
    final library = first.fileWorkspace.sources.single;
    expect(browser(first).session!.tabs, isEmpty);
    browser(first).session!.tabs = [
      (source: library.id, folder: const ResourceId('trips'), trash: false),
    ];
    first.keepSession();
    await first.storage.flush();
    first.dispose();

    final second = await begin();
    expect(browser(second).session!.tabs.single.folder.value, 'trips');
    // Closed by hand, it starts anew.
    second.controller.close(
      second.controller.windows
          .firstWhere((w) => w.app.id == DesktopViewModel.files)
          .id,
    );
    second.controller.open(DesktopViewModel.files);
    await t.pump();
    expect(browser(second).session!.tabs, isEmpty);
    second.dispose();
  });

  test('Otter comes back with the windows it had', () async {
    final fixture = StorageFixture();
    Future<DesktopViewModel> begin() async {
      final model = DesktopViewModel(await DesktopStorage.open(fixture));
      model.controller.viewport(const Size(1200, 800));
      model.start();
      return model;
    }

    List<(AppId, Placement, int)> open(DesktopViewModel model) => [
      for (final window in model.controller.windows)
        (window.app.id, window.placement, window.record.desktop),
    ];

    final first = await begin();
    expect(open(first), hasLength(2));
    for (final window in first.controller.windows) {
      first.controller.close(window.id);
    }
    final settings = first.controller.open(DesktopViewModel.settings)!;
    first.controller
      ..addDesktop()
      ..showDesktop(1);
    final files = first.controller.open(DesktopViewModel.files)!;
    first.controller.maximize(files);
    first
      ..keepSession()
      // On a monitor the places are the monitor's.
      ..changeScreen(monitor: true);
    final had = open(first);
    expect(had.map((w) => w.$3), [0, 1]);
    first.controller.close(settings);
    first.keepSession();
    await first.storage.flush();
    first.dispose();

    // Left again before anything showed, it still knows them.
    final early = DesktopViewModel(await DesktopStorage.open(fixture));
    early.keepSession();
    await early.storage.flush();
    early.dispose();

    final second = await begin();
    expect(open(second), had);
    expect(second.controller.desktop, 1);

    // A layout the person saved goes first, if they want that.
    second.controller
      ..close(second.controller.windows.last.id)
      ..saveLayout();
    second.preferences.restoreOnStart = true;
    await second.storage.flush();
    second.dispose();
    final third = await begin();
    expect(open(third).single.$1, DesktopViewModel.settings);

    // With nothing open there is nothing to come back to.
    third.preferences.restoreOnStart = false;
    third.controller.close(third.controller.windows.single.id);
    third.keepSession();
    await third.storage.flush();
    third.dispose();
    final fourth = await begin();
    expect(open(fourth), hasLength(2));
    fourth.dispose();
  });
}
