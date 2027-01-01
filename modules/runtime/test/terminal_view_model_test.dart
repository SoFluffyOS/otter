import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:xterm2/core.dart';

import 'fake_runtime.dart';

void main() {
  Future<(TerminalViewModel, FakeRuntime)> running() async {
    final runtime = FakeRuntime();
    final model = TerminalViewModel(runtime);
    addTearDown(model.dispose);
    model.terminal.resize(90, 30);
    _follow(model.start());
    await pumpEventQueue();
    return (model, runtime);
  }

  String line(TerminalViewModel model, int row) =>
      model.terminal.buffer.lines[row].getText().trimRight();

  test('the shell starts at the screen\'s size and follows it', () async {
    final (model, runtime) = await running();
    expect(model.status, TerminalStatus.running);
    expect(runtime.session.size, (columns: 90, rows: 30));
    model.terminal.resize(120, 40);
    expect(runtime.session.size, (columns: 120, rows: 40));
    // Starting again does nothing while it runs.
    await model.start();
    expect(runtime.sessions, hasLength(1));
  });

  test('shows what the shell prints, characters split or not', () async {
    final (model, runtime) = await running();
    runtime.session
      ..print('\x1b[31mred\x1b[0m\r\n')
      // "é" is two bytes, and may come in two pieces.
      ..printBytes([0x63, 0x61, 0x66, 0xc3])
      ..printBytes([0xa9]);
    await pumpEventQueue();
    expect(line(model, 0), 'red');
    expect(line(model, 1), 'café');
  });

  test('types into the shell, Ctrl held for one key', () async {
    final (model, runtime) = await running();
    model.terminal.textInput('ls');
    expect(runtime.session.takeTyped(), 'ls');
    model.toggleControl();
    expect(model.controlHeld, isTrue);
    model.terminal.textInput('c');
    expect(runtime.session.takeTyped(), '\x03');
    expect(model.controlHeld, isFalse);
    model.terminal.textInput('c');
    expect(runtime.session.takeTyped(), 'c');
    // With a key of the row, and let go by a second tap.
    model
      ..toggleControl()
      ..press(TerminalKey.arrowLeft);
    expect(runtime.session.takeTyped(), '\x1b[1;5D');
    expect(model.controlHeld, isFalse);
    model
      ..toggleControl()
      ..toggleControl()
      ..press(TerminalKey.escape);
    expect(runtime.session.takeTyped(), '\x1b');
  });

  test('Ctrl waits through what the terminal answers by itself', () async {
    final (model, runtime) = await running();
    model.toggleControl();
    // A program asks where the cursor is.
    runtime.session.print('\x1b[6n');
    await pumpEventQueue();
    expect(runtime.session.takeTyped(), '\x1b[1;1R');
    expect(model.controlHeld, isTrue);
  });

  test('the title is the shell\'s folder or a program\'s own', () async {
    final (model, runtime) = await running();
    expect(model.title, '');
    runtime.session.print('\x1b]7;file:///root/My 50% notes\x1b\\');
    await pumpEventQueue();
    expect(model.title, 'My 50% notes');
    runtime.session.print('\x1b]0;vim notes.txt\x07');
    await pumpEventQueue();
    expect(model.title, 'vim notes.txt');
    runtime.session.print('\x1b]7;file:///\x1b\\');
    await pumpEventQueue();
    expect(model.title, '/');
  });

  test('says how the shell ended and starts over on a clear screen', () async {
    final (model, runtime) = await running();
    final first = runtime.session..print('last words');
    await pumpEventQueue();
    first.end(3);
    await pumpEventQueue();
    expect(model.status, TerminalStatus.ended);
    expect(model.exitCode, 3);
    expect(first.closed, isTrue);
    expect(line(model, 0), 'last words');
    _follow(model.start());
    await pumpEventQueue();
    expect(runtime.sessions, hasLength(2));
    expect(model.status, TerminalStatus.running);
    expect(line(model, 0), '');
  });

  test('tells how the shell ended, unless the window was closed', () async {
    final told = <int>[];
    final runtime = FakeRuntime();
    final model = TerminalViewModel(runtime, onEnded: told.add);
    _follow(model.start());
    await pumpEventQueue();
    runtime.session.end(137);
    await pumpEventQueue();
    expect(told, [137]);
    _follow(model.start());
    await pumpEventQueue();
    model.dispose();
    await pumpEventQueue();
    expect(runtime.session.closed, isTrue);
    expect(told, [137]);
  });

  test('says why the shell couldn\'t start, and can try again', () async {
    final runtime = FakeRuntime(failure: 'no such file');
    final model = TerminalViewModel(runtime);
    addTearDown(model.dispose);
    await model.start();
    expect(model.status, TerminalStatus.failed);
    expect(model.failure, 'no such file');
    runtime.failure = null;
    _follow(model.start());
    await pumpEventQueue();
    expect(model.status, TerminalStatus.running);
  });

  test('closing the session closes the shell', () async {
    final runtime = FakeRuntime();
    final model = TerminalViewModel(runtime);
    _follow(model.start());
    await pumpEventQueue();
    model.dispose();
    await pumpEventQueue();
    expect(runtime.session.closed, isTrue);

    // Also when it closes before the shell has opened.
    final early = TerminalViewModel(runtime);
    _follow(early.start());
    early.dispose();
    await pumpEventQueue();
    expect(runtime.sessions, hasLength(2));
    expect(runtime.session.closed, isTrue);
  });

  test('a browser has no runtime', () async {
    final model = TerminalViewModel(const UnavailableRuntime());
    addTearDown(model.dispose);
    expect(model.available, isFalse);
    await model.start();
    expect(model.status, TerminalStatus.starting);
  });
}

/// A session's start completes when its shell ends: nothing to wait for.
void _follow(Future<void> session) => session.ignore();
