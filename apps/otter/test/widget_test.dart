import 'dart:async';
import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:otter/main.dart' as app;
import 'package:otter/wiring/platform_notes_io.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_desktop/ui/widgets/note_editor.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'support.dart';

class MemoryBackend implements PreferencesBackend {
  final data = <String, Object?>{};
  bool fail = false;

  @override
  Future<Map<String, Object?>> read(Set<String> keys) async => Map.of(data);

  @override
  Future<void> write(String key, String value) async {
    if (fail) {
      throw StateError('Cannot save');
    }
    data[key] = value;
  }
}

class FakeBattery implements BatteryBackend {
  @override
  Future<BatteryStatus?> read() async => (level: 64, power: PowerSource.usb);
}

void main() {
  late MemoryBackend backend;
  setUp(() => backend = MemoryBackend());

  Future<void> phone(WidgetTester t) async {
    await t.binding.setSurfaceSize(const Size(412, 840));
    addTearDown(() => t.binding.setSurfaceSize(null));
  }

  Future<void> start(WidgetTester t) async {
    final local = await DesktopStorage.open(backend);
    await t.pumpWidget(OtterApp(storage: local));
    await t.pumpAndSettle();
  }

  DesktopViewModel model(WidgetTester t) =>
      t.widget<OtterDesktop>(find.byType(OtterDesktop)).model;

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  /// A tap selects an item and a double tap opens it, as in Explorer.
  Future<void> open(WidgetTester t, Finder target) async {
    await tap(t, target);
    await tap(t, target);
  }

  testWidgets(
    'Otter starts locally even without the device preferences plugin',
    (t) async {
      await phone(t);
      var started = false;
      unawaited(app.main().then((_) => started = true));
      // On Linux it looks for PRoot, which takes real time and the test's.
      const step = Duration(milliseconds: 10);
      for (var i = 0; i < 500 && !started; i++) {
        await t.runAsync(() => Future<void>.delayed(step));
        await t.pump(step);
      }
      expect(started, isTrue);
      await t.pumpAndSettle();
      expect(find.text('Otter'), findsOneWidget);
      expect(findTooltip('Switch to Ferret'), findsNothing);
      await t.enterText(find.byType(EditableText), 'Hello Otter');
      await t.binding.setSurfaceSize(const Size(412, 354));
      await t.pumpAndSettle();
      expect(find.text('Hello Otter'), findsOneWidget);
      expect(findTooltip('Close').hitTestable(), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap(t, findTooltip('Notes · 1'));
      expect(find.text('Hello Otter'), findsOneWidget);
    },
  );

  testWidgets('Debian\'s programs are in the launcher with their icons, '
      'out of the dock', (t) async {
    await phone(t);
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    final started = <String>[];
    final programs = LinuxPrograms(
      '/nowhere',
      entries: const [
        DesktopEntry(
          id: 'foot',
          name: 'Foot',
          command: 'foot',
          icon: '/nowhere/foot.png',
        ),
      ],
      start: (command) async {
        started.add(command);
        return 0;
      },
    );
    final linuxApps = LinuxApps(compositor, programs: programs);
    addTearDown(() {
      linuxApps.dispose();
      programs.dispose();
      server.close();
      compositor.dispose();
    });
    final local = await DesktopStorage.open(backend);
    await t.pumpWidget(OtterApp(storage: local, linuxApps: linuxApps));
    await t.pumpAndSettle();
    expect(findTooltip('Open Foot'), findsNothing);
    await tap(t, findTooltip('Launcher'));
    final icon = find.byType(ProgramIcon);
    expect(icon, findsOneWidget);
    expect(t.widget<ProgramIcon>(icon).path, '/nowhere/foot.png');
    final tile = t.getSize(icon);
    expect(tile.width, tile.height);
    await tap(t, find.text('Foot'));
    expect(started, ['foot']);
    expect(find.text('Starting Foot…'), findsOneWidget);
  });

  testWidgets('Windows programs open from the launcher', (t) async {
    await phone(t);
    final session = WindowsSession(_SlowEngine());
    var installed = false;
    final windows = WindowsApps(session, installed: () => installed);
    addTearDown(() {
      windows.dispose();
      session.dispose();
    });
    final local = await DesktopStorage.open(backend);
    await t.pumpWidget(OtterApp(storage: local, windowsApps: windows));
    await t.pumpAndSettle();
    await tap(t, findTooltip('Launcher'));
    expect(find.text('Notepad'), findsNothing);
    await tap(t, findTooltip('Launcher'));
    installed = true;
    await tap(t, findTooltip('Launcher'));
    expect(find.byType(WindowsAppIcon), findsNWidgets(3));
    await tap(t, find.text('Notepad'));
    expect(find.text('Starting Windows…'), findsOneWidget);

    // In the background it goes on. Without Otter nobody could reach it.
    void to(AppLifecycleState state) =>
        t.binding.handleAppLifecycleStateChanged(state);
    addTearDown(() => to(AppLifecycleState.resumed));
    to(AppLifecycleState.paused);
    expect(session.state, WindowsState.starting);
    // What is open is kept, as Android may end Otter there.
    expect(LayoutRecord.decode(local.session.read()), isNotEmpty);
    to(AppLifecycleState.detached);
    await t.pump();
    expect(session.state, WindowsState.off);
  });

  testWidgets('a bundled document creates a separate editable copy', (t) async {
    await phone(t);
    await start(t);
    await t.enterText(find.byType(EditableText), 'First draft');
    await tap(t, findTooltip('Open Files'));
    await open(t, find.text('Documents'));
    await open(t, find.text('Ideas.txt'));
    expect(find.textContaining('Ideas for a quieter morning'), findsOneWidget);
    await tap(t, find.text('Edit a copy'));
    expect(find.byType(DesktopTextEditor), findsNWidgets(2));
    final copy = t.widget<EditableText>(find.byType(EditableText).last);
    expect(copy.controller.text, contains('Ideas for a quieter morning'));
    await t.enterText(find.byType(EditableText).last, 'Local changes');
    await tap(t, findTooltip('Minimize').last);
    expect(find.textContaining('Ideas for a quieter morning'), findsOneWidget);
    await tap(t, findTooltip('Notes · 1'));
    expect(
      t.widget<EditableText>(find.byType(EditableText).last).controller.text,
      'First draft',
    );
    expect(backend.data, isEmpty);
  });

  testWidgets('a note is there again the next time', (t) async {
    await phone(t);
    final folder = Directory.systemTemp.createTempSync('otter_notes_');
    addTearDown(() => folder.deleteSync(recursive: true));
    // Files work in real time only, and each step of a save needs a turn: as
    // many as it takes until [done], when a slow disk is awaited.
    Future<void> settle([bool Function()? done]) async {
      for (var i = 0; i < 20 || i < 1000 && !(done?.call() ?? true); i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await t.pumpAndSettle();
      }
    }

    Future<void> launch([bool Function()? done]) async {
      final local = await DesktopStorage.open(backend);
      await t.pumpWidget(
        OtterApp(
          key: UniqueKey(),
          storage: local,
          notes: FolderNotes(folder.path),
        ),
      );
      await settle(done);
    }

    // The front note's text, or null while no note shows.
    String? shown() => t
        .widgetList<EditableText>(find.byType(EditableText))
        .lastOrNull
        ?.controller
        .text;
    int notes() => t.widgetList(find.byType(NoteEditor)).length;

    bool holds(String note, String text) {
      final file = File('${folder.path}/$note.txt');
      return file.existsSync() && file.readAsStringSync() == text;
    }

    await launch(() => shown() == '');
    expect(shown(), isEmpty);
    expect(find.text('Saved as you type'), findsOneWidget);
    await t.enterText(find.byType(EditableText), 'Milk\nEggs');
    await t.pump(const Duration(seconds: 1));
    await settle(() => holds('Milk', 'Milk\nEggs'));
    expect(holds('Milk', 'Milk\nEggs'), isTrue);

    // Another one, written when its window closes.
    await tap(t, findTooltip('New note'));
    await settle(() => notes() == 2);
    await t.enterText(find.byType(EditableText).last, 'Bread');
    await tap(t, findTooltip('Close').last);
    await settle(() => holds('Bread', 'Bread') && notes() == 1);
    expect(holds('Bread', 'Bread'), isTrue);
    expect(find.byType(NoteEditor), findsOneWidget);

    // Otter starts again with the last one, and the menu has the other.
    File('${folder.path}/Milk.txt').setLastModifiedSync(DateTime(2026));
    await launch(() => shown() == 'Bread');
    expect(shown(), 'Bread');
    await tap(t, findTooltip('Open a note'));
    await tap(t, find.text('Milk'));
    await settle(() => shown() == 'Milk\nEggs' && notes() == 2);
    expect(shown(), 'Milk\nEggs');
    expect(find.byType(NoteEditor), findsNWidgets(2));
    // One that is open comes to the front instead of opening twice.
    await tap(t, findTooltip('Open a note').last);
    await tap(t, find.text('Bread').last);
    await settle(() => shown() == 'Bread');
    expect(find.byType(NoteEditor), findsNWidgets(2));
    expect(shown(), 'Bread');
    await t.pumpWidget(const SizedBox());
    await settle();
  });

  testWidgets(
    'preferences, custom keys and a chosen layout survive a fresh app instance',
    (t) async {
      await phone(t);
      await start(t);
      await t.enterText(
        find.byType(EditableText),
        'Draft must stay out of storage',
      );
      await tap(t, findTooltip('Open Settings'));
      await tap(t, find.text('Light'));
      await tap(t, findTooltip('Violet'));
      await tap(t, find.text('Dock & windows'));
      await tap(t, find.text('Open saved layout at startup'));
      await tap(t, find.text('Save layout'));
      await tap(t, find.text('Shortcuts'));
      await tap(t, find.text('Next window'));
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyF);
      await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      await model(t).storage.flush();
      expect(
        backend.data.keys,
        unorderedEquals([
          DesktopStorage.preferencesKey,
          DesktopStorage.layoutKey,
        ]),
      );
      expect(
        backend.data.values.join(),
        isNot(contains('Draft must stay out of storage')),
      );
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await start(t);
      final session = model(t);
      expect(session.preferences.dark, isFalse);
      expect(session.preferences.accent, DesktopAccent.violet);
      expect(session.preferences.keymap.letter(DesktopCommand.cycle), 'F');
      expect(session.preferences.restoreOnStart, isTrue);
      expect(session.controller.windows, hasLength(2));
      expect(session.controller.active?.app.id, DesktopViewModel.settings);
      expect(find.text('Draft must stay out of storage'), findsNothing);
      await tap(t, findTooltip('Minimize').last);
      expect(find.text('Start writing…'), findsOneWidget);
    },
  );

  testWidgets(
    'the tray explains local storage and offers a failed write retry',
    (t) async {
      await start(t);
      void checkTray(String name) {
        expect(
          t.getSemantics(find.text('Otter')),
          isSemantics(label: name, isButton: true, hasTapAction: true),
        );
      }

      checkTray('About Otter');
      await tap(t, find.text('Otter'));
      expect(find.text('Local desktop preview'), findsOneWidget);
      await tap(t, find.text('Settings'));
      backend.fail = true;
      await tap(t, find.text('Light'));
      expect(model(t).storage.state, StorageState.writeFailed);
      checkTray('Otter. Some changes could not be saved');
      await tap(t, find.text('Otter'));
      backend.fail = false;
      await tap(t, find.text('Retry saving'));
      expect(model(t).storage.state, StorageState.ready);
      expect(backend.data, contains(DesktopStorage.preferencesKey));
      await tap(t, find.text('Done'));
      checkTray('About Otter');
    },
  );

  testWidgets(
    'a failed save becomes a notice with Try again beside the battery',
    (t) async {
      await t.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final local = await DesktopStorage.open(backend);
      await t.pumpWidget(OtterApp(storage: local, battery: FakeBattery()));
      await t.pumpAndSettle();
      // The dock shows the battery's level only when it runs low.
      expect(find.text('64 %'), findsNothing);
      expect(findTooltip('Notifications'), findsOneWidget);

      await tap(t, findTooltip('Open Settings'));
      backend.fail = true;
      await tap(t, find.text('Light'));
      expect(
        find.bySemanticsLabel(
          'Notifications, 1 new. Battery 64 %, Charging over USB',
        ),
        findsOneWidget,
      );

      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyO);
      await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
      expect(find.text("Some changes weren't saved"), findsOneWidget);
      expect(find.text('Do Not Disturb'), findsNothing);
      expect(find.text('64 %'), findsOneWidget);
      expect(findTooltip('Charging over USB'), findsOneWidget);

      backend.fail = false;
      await tap(t, find.text('Try again'));
      expect(model(t).storage.state, StorageState.ready);
      expect(find.text('No notifications'), findsOneWidget);
      expect(backend.data, contains(DesktopStorage.preferencesKey));
    },
  );

  testWidgets('the about dialog lists registered licenses', (t) async {
    // An earlier test runs main, which registers the long Inter license.
    LicenseRegistry.reset();
    LicenseRegistry.addLicense(
      () => Stream.value(
        const LicenseEntryWithLineBreaks(['sample_font'], 'Free to share.'),
      ),
    );
    addTearDown(LicenseRegistry.reset);
    await start(t);
    await tap(t, find.text('Otter'));
    await tap(t, find.text('Licenses'));
    expect(find.text('sample_font'), findsOneWidget);
    expect(find.text('Free to share.'), findsOneWidget);
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.binding.setSurfaceSize(const Size(320, 160));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await tap(t, find.text('Close'));
    expect(find.text('Local desktop preview'), findsOneWidget);
  });

  testWidgets('package search keeps the complete notice through a resize', (
    t,
  ) async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    LicenseRegistry.addLicense(
      () => Stream.fromIterable(const [
        LicenseEntryWithLineBreaks(['sample_icon'], 'An icon license.'),
        LicenseEntryWithLineBreaks(['font_tools_api'], 'An API license.'),
        LicenseEntryWithLineBreaks([
          'sample_font',
          'font_tools',
        ], 'First paragraph.\n\nSecond paragraph.'),
      ]),
    );
    await phone(t);
    await start(t);
    await tap(t, find.text('Otter'));
    await tap(t, find.text('Licenses'));
    final search = find.descendant(
      of: find.byType(DesktopSearch),
      matching: find.byType(EditableText),
    );
    await t.enterText(search, ' FONT_Tools ');
    await t.pumpAndSettle();
    expect(find.text('sample_icon'), findsNothing);
    expect(find.text('sample_font, font_tools'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('sample_font, font_tools')).dy,
      lessThan(t.getTopLeft(find.text('font_tools_api')).dy),
    );
    expect(find.text('First paragraph.'), findsOneWidget);
    expect(find.text('Second paragraph.'), findsOneWidget);
    await t.binding.setSurfaceSize(const Size(480, 245));
    await t.pumpAndSettle();
    expect(t.widget<EditableText>(search).focusNode.hasFocus, isTrue);
    await t.enterText(search, 'absent');
    await t.pumpAndSettle();
    expect(find.text('No matching packages'), findsOneWidget);
    await tap(t, findTooltip('Clear search'));
    expect(find.text('An icon license.'), findsOneWidget);
    await tap(t, find.text('Close'));
    expect(find.text('Local desktop preview'), findsOneWidget);
    expect(backend.data, isEmpty);
  });

  testWidgets(
    'wide layouts open local tools and preserve their documents across viewport changes',
    (t) async {
      await t.binding.setSurfaceSize(const Size(1366, 768));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await start(t);
      final desktop = model(t).controller;
      expect(desktop.windows.map((window) => window.app.id), [
        DesktopViewModel.files,
        DesktopViewModel.notes,
      ]);
      final right = desktop.windows.last.bounds;
      await t.enterText(find.byType(EditableText), 'Keep this');
      await t.binding.setSurfaceSize(const Size(390, 352));
      await t.pumpAndSettle();
      expect(findTooltip('Close').hitTestable(), findsOneWidget);
      await t.binding.setSurfaceSize(const Size(1366, 768));
      await t.pumpAndSettle();
      expect(desktop.windows.last.bounds, right);
      expect(find.text('Keep this'), findsOneWidget);
    },
  );
}

/// An engine that takes its time.
class _SlowEngine implements WindowsEngine {
  @override
  Future<WindowsRun> start({
    required int width,
    required int height,
    required int dpi,
  }) => Completer<WindowsRun>().future;
}
