import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';

import 'fake_runtime.dart';

void main() {
  test(
    'runs a command in the current folder and keeps what it printed',
    () async {
      final runtime = FakeRuntime(
        script: {
          'ls': ([(text: 'notes.txt', error: false, partial: false)], 0),
          'cat nope': (
            [(text: 'cat: nope: No such file', error: true, partial: false)],
            1,
          ),
        },
      );
      final model = TerminalViewModel(runtime);
      addTearDown(model.dispose);
      await model.submit('ls');
      await model.submit('  cat nope ');
      expect(runtime.runs, [
        ('ls', '/home/otter'),
        ('cat nope', '/home/otter'),
      ]);
      expect(model.entries.first.lines.single.text, 'notes.txt');
      expect(model.entries.last.lines.single.error, isTrue);
      expect(model.entries.last.exitCode, 1);
      expect(model.running, isFalse);
    },
  );

  test('cd moves between folders that exist, and clear empties', () async {
    final runtime = FakeRuntime(
      folders: {'/home/otter', '/home/otter/Notes', '/sdcard'},
      script: {'pwd': (const [], 0)},
    );
    final model = TerminalViewModel(runtime);
    addTearDown(model.dispose);
    await model.submit('cd Notes');
    expect(model.folder, '/home/otter/Notes');
    await model.submit('cd "/sdcard"');
    expect(model.folder, '/sdcard');
    await model.submit('cd missing');
    expect(model.folder, '/sdcard');
    expect(model.entries.last.lines.single.text, contains('no such folder'));
    await model.submit('pwd');
    expect(runtime.runs.single, ('pwd', '/sdcard'));
    await model.submit('cd');
    expect(model.folder, '/home/otter');
    await model.submit('clear');
    expect(model.entries, isEmpty);
  });

  test(
    'a long run can be stopped, and nothing else starts meanwhile',
    () async {
      final runtime = FakeRuntime();
      final model = TerminalViewModel(runtime);
      addTearDown(model.dispose);
      final running = model.submit('sleep 100');
      await pumpEventQueue();
      expect(model.running, isTrue);
      await model.submit('ls');
      expect(runtime.runs, hasLength(1));
      runtime.held!.lines.add((text: 'zzz', error: false, partial: false));
      model.stop();
      await running;
      expect(model.running, isFalse);
      expect(model.entries.single.stopped, isTrue);
      expect(model.entries.single.lines.single.text, 'zzz');
    },
  );

  test('keeps only the newest lines of a long output', () async {
    final runtime = FakeRuntime(
      script: {
        'seq': (
          [
            for (var i = 1; i <= 10; i++)
              (text: '$i', error: false, partial: false),
          ],
          0,
        ),
      },
    );
    final model = TerminalViewModel(runtime, maxLines: 4);
    addTearDown(model.dispose);
    await model.submit('seq');
    expect(model.entries.single.lines.map((l) => l.text), [
      '7',
      '8',
      '9',
      '10',
    ]);
    expect(model.entries.single.dropped, 6);
  });

  test('Up and Down walk through earlier commands', () async {
    final model = TerminalViewModel(
      FakeRuntime(script: {'a': (const [], 0), 'b': (const [], 0)}),
    );
    addTearDown(model.dispose);
    await model.submit('a');
    await model.submit('b');
    await model.submit('b');
    expect(model.previous(), 'b');
    expect(model.previous(), 'a');
    expect(model.previous(), isNull);
    expect(model.next(), 'b');
    expect(model.next(), '');
    expect(model.next(), isNull);
  });

  test('a browser has no runtime', () async {
    final model = TerminalViewModel(const UnavailableRuntime());
    addTearDown(model.dispose);
    expect(model.available, isFalse);
    await model.submit('ls');
    expect(model.entries, isEmpty);
  });
}
