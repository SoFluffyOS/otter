import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

class FakeOutput implements SoundOutput {
  final said = <String>[];

  @override
  Future<void> open(String path) async => said.add('open $path');

  @override
  Future<void> close() async => said.add('close');
}

void main() {
  late Directory root;
  late FakeOutput output;
  late List<Completer<int>> runs;

  setUp(() {
    root = Directory.systemTemp.createTempSync('otter_sound_');
    addTearDown(() => root.deleteSync(recursive: true));
    output = FakeOutput();
    runs = [];
  });

  SoundHost host({Duration settled = Duration.zero}) => SoundHost(
    root: root.path,
    runtimeFolder: '/device/run',
    output: output,
    settled: settled,
    start: (command) {
      expect(command, SoundHost.command);
      expect(output.said.last, startsWith('open'), reason: 'the pipe first');
      runs.add(Completer());
      return runs.last.future;
    },
  );
  void install() =>
      File('${root.path}/usr/bin/pulseaudio').createSync(recursive: true);

  test('sound waits for PulseAudio to be installed, and starts once', () async {
    final sound = host()..check();
    await pumpEventQueue();
    expect(runs, isEmpty);
    expect(output.said, isEmpty);

    install();
    sound
      ..check()
      ..check();
    await pumpEventQueue();
    expect(runs, hasLength(1));
    expect(output.said, ['open /device/run/otter-sound']);
    expect(SoundHost.command, contains('file=/run/user/0/otter-sound'));

    await sound.dispose();
    runs.single.complete(0);
    await pumpEventQueue();
    expect(runs, hasLength(1), reason: 'Otter closed');
    expect(output.said.last, 'close');
  });

  test(
    'PulseAudio starts again after a crash, not when it can\'t run',
    () async {
      install();
      final sturdy = host()..check();
      await pumpEventQueue();
      runs.single.complete(1);
      await pumpEventQueue();
      expect(runs, hasLength(2));
      await sturdy.dispose();

      runs.clear();
      output.said.clear();
      host(settled: const Duration(minutes: 1)).check();
      await pumpEventQueue();
      runs.single.complete(1);
      await pumpEventQueue();
      expect(runs, hasLength(1));
      expect(output.said.last, 'close');
    },
  );
}
