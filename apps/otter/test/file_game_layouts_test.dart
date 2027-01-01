import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/file_game_layouts.dart';

void main() {
  test('each game\'s controls are a file, kept and deleted', () async {
    final folder = Directory.systemTemp.createTempSync('game-layouts');
    addTearDown(() => folder.deleteSync(recursive: true));
    final layouts = FileGameLayouts(support: () async => folder);
    expect(await layouts.read('com.example.game'), isNull);
    await layouts.write('com.example.game', 'first');
    await layouts.write('com.example.game', 'second');
    await layouts.write('com.example.other', 'other');
    expect(await layouts.read('com.example.game'), 'second');
    await layouts.delete('com.example.game');
    await layouts.delete('com.example.game');
    expect(await layouts.read('com.example.game'), isNull);
    expect(await layouts.read('com.example.other'), 'other');
    expect(
      [
        for (final f in folder.listSync(recursive: true).whereType<File>())
          f.uri.pathSegments.last,
      ],
      ['com.example.other.json'],
    );
  });
}
