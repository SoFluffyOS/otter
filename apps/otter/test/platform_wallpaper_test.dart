import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/platform_wallpaper_io.dart';

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('otter_wallpaper'));
  tearDown(() => folder.deleteSync(recursive: true));

  test('keeps one picture, replaces it whole and lets it go', () async {
    final store = FileWallpaperStore(
      () async => File('${folder.path}/inner/wallpaper'),
    );
    expect(await store.read(), isNull);
    await store.write(Uint8List.fromList([1, 2, 3]));
    await store.write(Uint8List.fromList([4, 5]));
    expect(await store.read(), [4, 5]);
    expect(File('${folder.path}/inner/wallpaper.new').existsSync(), isFalse);
    await store.delete();
    await store.delete();
    expect(await store.read(), isNull);
  });
}
