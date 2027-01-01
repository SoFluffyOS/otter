import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_runtime/services/native_tools_runtime.dart';
import 'package:otter_runtime/services/pty_session.dart';

/// Real shells in real terminal devices.
void main() {
  late Directory home;

  setUp(() => home = Directory.systemTemp.createTempSync('otter_pty_'));
  tearDown(() => home.deleteSync(recursive: true));

  Future<(TerminalSession, StringBuffer)> open(TerminalSize size) async {
    final runtime = NativeToolsRuntime(
      locateHome: () async => home.path,
      environment: const {'SHELL': '/bin/sh'},
    );
    final session = await runtime.open(size);
    addTearDown(session.close);
    final printed = StringBuffer();
    session.output
        .cast<List<int>>()
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(printed.write);
    return (session, printed);
  }

  Future<void> until(bool Function() ready) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!ready()) {
      if (DateTime.now().isAfter(deadline)) fail('waited too long');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  void type(TerminalSession session, String text) =>
      session.write(utf8.encode(text));

  group('a shell', () {
    test('is in a terminal of the right size, and hears it change', () async {
      final (session, printed) = await open((columns: 91, rows: 31));
      type(session, 'test -t 0 && echo "tty=\$TERM" && stty size\n');
      await until(() => '$printed'.contains('31 91'));
      expect('$printed', contains('tty=xterm-256color'));
      session.resize((columns: 70, rows: 20));
      type(session, 'stty size\n');
      await until(() => '$printed'.contains('20 70'));
    });

    test('hands typed input to programs, and Ctrl+C stops them', () async {
      final (session, printed) = await open((columns: 80, rows: 24));
      type(session, 'read name; echo "hello <\$name>"\n');
      type(session, 'otter\n');
      await until(() => '$printed'.contains('hello <otter>'));
      type(session, 'sleep 60\n');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      type(session, '\x03');
      type(session, 'echo "still <here>"\n');
      await until(() => '$printed'.contains('still <here>\r\n'));
    });

    test('starts in the home folder and says how it ended', () async {
      final (session, printed) = await open((columns: 200, rows: 24));
      type(session, 'pwd; exit 7\n');
      expect(await session.exitCode.timeout(const Duration(seconds: 10)), 7);
      expect(
        '$printed',
        contains(home.uri.pathSegments[home.uri.pathSegments.length - 2]),
      );
    });

    test('ends when the system kills what runs it', () async {
      final (session, printed) = await open((columns: 80, rows: 24));
      type(session, 'echo "parent=\$PPID."\n');
      final parent = RegExp(r'parent=(\d+)\.');
      await until(() => parent.hasMatch('$printed'));
      // The process that waits for the shell. It must be that one, and not
      // the test's own or the system's first.
      final waits = int.parse(parent.firstMatch('$printed')!.group(1)!);
      expect(waits, isNot(anyOf(pid, 0, 1)));
      Process.killPid(waits, ProcessSignal.sigkill);
      expect(await session.exitCode.timeout(const Duration(seconds: 10)), 137);
    });

    test('takes its programs with it when it closes', () async {
      final (session, printed) = await open((columns: 80, rows: 24));
      type(session, 'sh -c \'echo "pid=\$\$."; sleep 60\'\n');
      final pid = RegExp(r'pid=(\d+)\.');
      await until(() => pid.hasMatch('$printed'));
      final program = int.parse(pid.firstMatch('$printed')!.group(1)!);
      await session.close();
      await until(
        () => Process.runSync('ps', ['-p', '$program']).exitCode != 0,
      );
    });
  }, skip: Platform.isWindows ? 'These are Unix shells' : false);

  test('a missing shell is reported', () async {
    await expectLater(
      PtyTerminalSession.start(
        (
          executable: '/nowhere/shell',
          arguments: const [],
          folder: null,
          environment: const {},
        ),
        (columns: 80, rows: 24),
      ),
      throwsA(isA<TerminalStartException>()),
    );
  });
}
