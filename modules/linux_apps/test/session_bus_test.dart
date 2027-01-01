import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

void main() {
  late Directory root;
  late List<Completer<int>> runs;

  setUp(() {
    root = Directory.systemTemp.createTempSync('otter_bus_');
    addTearDown(() => root.deleteSync(recursive: true));
    runs = [];
  });

  SessionBus bus({Duration settled = Duration.zero}) => SessionBus(
    root: root.path,
    settled: settled,
    start: (command) {
      expect(command, SessionBus.command);
      runs.add(Completer());
      return runs.last.future;
    },
  );
  void install() =>
      File('${root.path}/usr/bin/dbus-daemon').createSync(recursive: true);

  test('the bus waits for a program to bring it, and starts once', () async {
    final one = bus()..check();
    expect(runs, isEmpty);
    install();
    one
      ..check()
      ..check();
    expect(runs, hasLength(1));
    one.dispose();
    runs.single.complete(0);
    await pumpEventQueue();
    expect(runs, hasLength(1), reason: 'Otter closed');
  });

  test('it starts again after a crash, not when it can\'t run', () async {
    install();
    final sturdy = bus()..check();
    runs.single.complete(1);
    await pumpEventQueue();
    expect(runs, hasLength(2));
    sturdy.dispose();

    runs.clear();
    bus(settled: const Duration(minutes: 1)).check();
    runs.single.complete(1);
    await pumpEventQueue();
    expect(runs, hasLength(1));
  });
}
