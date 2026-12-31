import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/platform_clipboard.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.sofluffy.otter/clipboard');

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  test('Android says when its clipboard last changed', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      expect(call.method, 'stamp');
      return 1234;
    });
    expect(await const PlatformClipboard().stamp(), 1234);
  });

  test('other platforms don\'t say', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(await const PlatformClipboard().stamp(), isNull);
  });
}
