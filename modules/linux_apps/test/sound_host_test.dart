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

class FakeInput implements SoundInput {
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

  group('the microphone', () {
    late FakeInput input;
    late List<String> asked;
    late int connects;

    setUp(() {
      input = FakeInput();
      asked = [];
      connects = 0;
      install();
    });

    SoundHost host() => SoundHost(
      root: root.path,
      runtimeFolder: '/device/run',
      output: output,
      input: input,
      settled: Duration.zero,
      start: (command) async {
        switch (command) {
          case SoundHost.command:
            runs.add(Completer());
            return runs.last.future;
          case SoundHost.connectCommand:
            asked.add('connect');
            return connects;
          case SoundHost.disconnectCommand:
            asked.add('disconnect');
            return 0;
        }
        fail('unknown: $command');
      },
    );

    test('reaches programs only while it is on', () async {
      final sound = host()..check();
      await pumpEventQueue();
      expect(asked, isEmpty);
      expect(input.said, isEmpty);

      sound.microphone = true;
      await pumpEventQueue();
      expect(asked, ['connect']);
      expect(input.said, ['open /device/run/otter-microphone']);
      expect(
        SoundHost.connectCommand,
        contains('file=/run/user/0/otter-microphone'),
      );

      sound.microphone = false;
      expect(input.said.last, 'close', reason: 'at once');
      await pumpEventQueue();
      expect(asked, ['connect', 'disconnect']);
      await sound.dispose();
    });

    test('comes with PulseAudio, and again after a crash', () async {
      final sound = host()..microphone = true;
      await pumpEventQueue();
      expect(asked, isEmpty, reason: 'PulseAudio doesn\'t run yet');
      sound.check();
      await pumpEventQueue();
      expect(asked, ['connect']);

      runs.single.complete(1);
      await pumpEventQueue();
      expect(asked, ['connect', 'connect']);
      expect(input.said, [
        'open /device/run/otter-microphone',
        'close',
        'open /device/run/otter-microphone',
      ]);
      await sound.dispose();
      expect(input.said.last, 'close');
    });

    test('stays closed when PulseAudio takes none', () async {
      connects = 1;
      final sound = host()
        ..check()
        ..microphone = true;
      await pumpEventQueue();
      expect(asked, ['connect']);
      expect(input.said, isEmpty);
      await sound.dispose();
    });
  });
}
