import 'dart:ui' as ui;

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';

void main() {
  const channel = MethodChannel('dev.sofluffy.otter/screenshots');

  test(
    'a picture of the desktop is kept, and its notice leads to it',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? path;
      Uint8List? png;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'supported') return true;
        png = (call.arguments as Map)['png'] as Uint8List;
        return path;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final desktop = DesktopViewModel(DesktopStorage.temporary());
      addTearDown(desktop.dispose);
      final screenshots = (await Screenshots.forPlatform())!;
      const phone = SourceId('phone');

      Future<void> take() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawPaint(ui.Paint());
        final image = await recorder.endRecording().toImage(4, 3);
        await screenshots.keep(image, desktop, source: phone);
        expect(image.debugDisposed, isTrue);
      }

      String title() =>
          desktop.notifications.find(Screenshots.id)!.lines.single.title;

      // No room for it: nothing to show.
      await take();
      expect(title(), "The screenshot couldn't be saved");
      desktop.notifications.open(Screenshots.id);
      expect(desktop.filesRoute.take(), isNull);

      path = '/storage/emulated/0/Pictures/Screenshots/one.png';
      await take();
      expect(png!.sublist(1, 4), 'PNG'.codeUnits);
      expect(title(), 'Screenshot saved');
      desktop.notifications.open(Screenshots.id);
      expect(desktop.filesRoute.take(), (
        source: phone,
        folder: const ResourceId('/storage/emulated/0/Pictures/Screenshots'),
        item: ResourceId(path),
      ));
    },
  );

  test('pictures are named as Android names its own', () {
    expect(
      Screenshots.fileName(DateTime(2027, 1, 2, 9, 5, 7)),
      'Screenshot_20270102-090507.png',
    );
  });
}
