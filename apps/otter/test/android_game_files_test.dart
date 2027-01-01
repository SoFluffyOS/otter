import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/android_game_files.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('dev.sofluffy.otter/files');

  test('controls go out to a file named after the game, and in', () async {
    final calls = <MethodCall>[];
    Uint8List? answer = Uint8List(0);
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    const files = AndroidGameFiles('Cars: 2/3');

    expect(await files.save('{"ô": 1}'), isTrue);
    final arguments = calls.single.arguments as Map;
    expect(arguments['name'], 'Cars  2 3 controls.json');
    answer = arguments['bytes'] as Uint8List;
    expect(await files.open(), '{"ô": 1}');

    // The person went back.
    answer = null;
    expect(await files.save('{}'), isFalse);
    expect(await files.open(), isNull);
  });
}
