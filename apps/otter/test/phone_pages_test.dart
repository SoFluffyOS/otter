import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_display/testing.dart';
import 'package:otter_monitor/otter_monitor.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';

class _Files implements PlatformFiles {
  int checks = 0;

  @override
  Future<void> recheck() async => checks++;

  @override
  List<FileSource> get sources => [DocumentLibrary()];

  @override
  String get notes => '';

  @override
  HostFolders get folders => const HostFolders([]);

  @override
  List<WindowsDrive> get drives => const [];

  @override
  Future<bool> open(FileRef file) async => false;

  @override
  void attach(FileWorkspace workspace) {}
}

void main() {
  testWidgets('the monitor says to look at the phone, and Files checks its '
      'access once the person is back', (t) async {
    final files = _Files();
    final displays = FakeDisplayService()..attach(FakeDisplayService.monitor());
    final monitor = MonitorViewModel(displays, MemoryMonitorPreferences());
    addTearDown(monitor.dispose);
    await t.pumpWidget(
      OtterApp(
        storage: DesktopStorage.temporary(),
        files: files,
        monitor: monitor,
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(MonitorFrame), findsOneWidget);
    final notice = find.text('Look at your phone');

    /// What Android's side calls.
    Future<void> call(String method) =>
        t.binding.defaultBinaryMessenger.handlePlatformMessage(
          'dev.sofluffy.otter/phone',
          const StandardMethodCodec().encodeMethodCall(MethodCall(method)),
          (_) {},
        );

    final checks = files.checks;
    await call('opened');
    await t.pumpAndSettle();
    expect(notice, findsOneWidget);
    expect(files.checks, checks);

    await call('back');
    await t.pumpAndSettle();
    expect(notice, findsNothing);
    expect(files.checks, checks + 1);
  });
}
