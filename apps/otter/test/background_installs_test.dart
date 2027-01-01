import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_install/otter_install.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.sofluffy.otter/installs');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<(String, Object?, Object?)> told;

  setUp(() {
    told = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      final arguments = call.arguments as Map?;
      told.add((call.method, arguments?['title'], arguments?['percent']));
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('an install shows a notification until it ends', () async {
    final debian = ValueNotifier<InstallNotice?>(null);
    final windows = ValueNotifier<InstallNotice?>(null);
    final installs = BackgroundInstalls([
      (debian, () => debian.value, ask: true),
      (windows, () => windows.value, ask: false),
    ]);
    windows.value = (title: 'Windows', progress: null);
    windows.value = (title: 'Windows', progress: .301);
    // Android limits how often a notification changes.
    windows.value = (title: 'Windows', progress: .302);
    windows.value = null;
    expect(told, [
      ('show', 'Windows', null),
      ('show', 'Windows', 30),
      ('hide', null, null),
    ]);

    told.clear();
    debian.value = (title: 'Debian', progress: 1);
    installs.dispose();
    debian.value = null;
    expect(told, [('show', 'Debian', 100), ('hide', null, null)]);
    debian.dispose();
    windows.dispose();
  });

  test('without the notification an install goes on', () async {
    messenger.setMockMethodCallHandler(channel, null);
    final debian = ValueNotifier<InstallNotice?>(null);
    final installs = BackgroundInstalls([
      (debian, () => debian.value, ask: true),
    ]);
    debian.value = (title: 'Debian', progress: 0);
    await pumpEventQueue();
    installs.dispose();
    await pumpEventQueue();
    debian.dispose();
  });
}
