import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:otter/wiring/otter_app.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

void main() {
  testWidgets('Linux programs hear whether Otter is dark, and its accent', (
    t,
  ) async {
    final root = Directory.systemTemp.createTempSync('appearance');
    addTearDown(() => root.deleteSync(recursive: true));
    final appearance = LinuxAppearance(root: root.path);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await t.pumpWidget(
      OtterApp(
        storage: DesktopStorage.temporary(),
        linuxAppearance: appearance,
      ),
    );
    await t.pumpAndSettle();
    final preferences = t
        .widget<FluffyDesktop>(find.byType(FluffyDesktop))
        .preferences!;
    preferences.theme = DesktopTheme.automatic;
    expect(appearance.dark, isFalse);
    preferences.theme = DesktopTheme.dark;
    expect(appearance.dark, isTrue);
    preferences.theme = DesktopTheme.automatic;
    expect(appearance.dark, isFalse);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(appearance.dark, isTrue);
    preferences.accent = DesktopAccent.green;
    expect(appearance.accent, DesktopAccent.green);
    await t.pumpWidget(const SizedBox());
  });
}
