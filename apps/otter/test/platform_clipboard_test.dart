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

  test('Android\'s clipboard takes and gives pictures', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const clipboard = PlatformClipboard();
    final calls = <MethodCall>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return switch (call.method) {
        'pictureTypes' => ['image/jpeg', 'image/png'],
        'readPicture' => Uint8List.fromList([1, 2]),
        _ => null,
      };
    });
    expect(clipboard.hasPictures, isTrue);
    expect(await clipboard.pictureTypes(), ['image/jpeg', 'image/png']);
    expect(await clipboard.readPicture('image/png'), [1, 2]);
    await clipboard.writePicture(Uint8List.fromList([3]), 'image/png');
    expect(calls[1].arguments, {'type': 'image/png'});
    expect(calls[2].method, 'writePicture');
    expect(calls[2].arguments, {
      'bytes': [3],
      'type': 'image/png',
    });
  });

  test('other platforms have only text', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    const clipboard = PlatformClipboard();
    expect(clipboard.hasPictures, isFalse);
    expect(await clipboard.stamp(), isNull);
    expect(await clipboard.pictureTypes(), isEmpty);
  });
}
