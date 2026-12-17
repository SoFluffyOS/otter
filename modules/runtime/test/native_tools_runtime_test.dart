import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_runtime/services/native_tools_runtime.dart';

void main() {
  late Directory home;
  late NativeToolsRuntime runtime;

  setUp(() async {
    home = await Directory.systemTemp.createTemp('otter_runtime_');
    await Directory('${home.path}${Platform.pathSeparator}Notes').create();
    runtime = NativeToolsRuntime(locateHome: () async => home.path);
  });

  tearDown(() => home.delete(recursive: true));

  Future<(List<RuntimeLine>, int)> collect(RuntimeRun run) async {
    final lines = await run.output.toList();
    return (lines, await run.exitCode);
  }

  test('picks the device\'s own shell', () {
    String shell(String system) => NativeToolsRuntime(
      locateHome: () async => '',
      operatingSystem: system,
    ).shellFor('ls').$1;
    expect(shell('android'), '/system/bin/sh');
    expect(shell('linux'), '/bin/sh');
    expect(shell('windows'), 'cmd');
  });

  test('runs a command in a folder and reports how it ended', () async {
    final (lines, code) = await collect(
      runtime.run('echo otter', folder: home.path),
    );
    expect(lines.map((l) => l.text.trim()), ['otter']);
    expect(code, 0);
    final (_, failed) = await collect(runtime.run('exit 3', folder: home.path));
    expect(failed, 3);
  });

  test('says so when the shell can\'t start', () async {
    final missing = '${home.path}${Platform.pathSeparator}gone';
    final (lines, code) = await collect(runtime.run('echo', folder: missing));
    expect(code, 127);
    expect(lines.single.error, isTrue);
  });

  test('stops a long command', () async {
    final run = runtime.run(
      Platform.isWindows ? 'ping -n 30 127.0.0.1' : 'sleep 30',
      folder: home.path,
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    run.stop();
    final code = await run.exitCode.timeout(const Duration(seconds: 10));
    expect(code, isNot(0));
  });

  test('finds folders, relative and absolute', () async {
    final notes = await runtime.resolveFolder(home.path, 'Notes');
    expect(notes, endsWith('Notes'));
    expect(await runtime.resolveFolder(notes!, '..'), isNotNull);
    expect(await runtime.resolveFolder(home.path, 'missing'), isNull);
    expect(
      await runtime.resolveFolder(notes, ''),
      await home.resolveSymbolicLinks(),
    );
  });
}
