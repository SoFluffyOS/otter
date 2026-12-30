import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:otter_windows_apps/otter_windows_apps.dart';
import 'package:wayland_server/wayland_server.dart';

/// The engine's end of one link.
class FakeLink implements Transport {
  void Function(Uint8List, List<Fd>)? _onData;
  void Function()? _onClosed;
  bool closed = false;
  final _sent = StringBuffer();

  /// The lines Otter sent.
  List<String> get lines => const LineSplitter().convert('$_sent');

  /// The lines sent since the last call.
  List<String> take() {
    final all = lines;
    _sent.clear();
    return all;
  }

  @override
  void start(
    void Function(Uint8List bytes, List<Fd> fds) onData,
    void Function() onClosed,
  ) {
    _onData = onData;
    _onClosed = onClosed;
  }

  @override
  void send(Uint8List bytes, List<Fd> fds) => _sent.write(utf8.decode(bytes));

  @override
  void close() => closed = true;

  void say(String line, [List<Fd> fds = const []]) =>
      _onData!(utf8.encode('$line\n'), fds);

  void sayBytes(List<int> bytes) =>
      _onData!(Uint8List.fromList(bytes), const []);

  void hangUp() => _onClosed!();
}

/// An engine without a Windows behind it.
class FakeEngine implements WindowsEngine {
  final runs = <FakeRun>[];
  ({int width, int height, int dpi})? screen;

  /// Thrown at the next start.
  Exception? broken;

  FakeRun get run => runs.last;

  @override
  Future<WindowsRun> start({
    required int width,
    required int height,
    required int dpi,
  }) async {
    screen = (width: width, height: height, dpi: dpi);
    if (broken case final error?) throw error;
    final run = FakeRun();
    runs.add(run);
    return run;
  }
}

class FakeRun implements WindowsRun {
  final links = <FakeLink>[];
  final _ended = Completer<int>();
  bool stopped = false;

  /// The link for the whole of Windows.
  FakeLink get desktop => links.first;

  /// The link for the window [id].
  FakeLink view(int id) =>
      links.lastWhere((link) => link.lines.first.startsWith('v $id '));

  @override
  Future<Transport> connect() async {
    final link = FakeLink();
    links.add(link);
    return link;
  }

  @override
  Future<int> get ended => _ended.future;

  void crash() => _ended.complete(1);

  @override
  Future<void> stop() async {
    stopped = true;
    if (!_ended.isCompleted) _ended.complete(0);
  }
}

/// Shared memory with [bytes] in it, as a file in [folder].
Fd memory(Directory folder, List<int> bytes) {
  final file = File('${folder.path}/memory')..writeAsBytesSync(bytes);
  return Fd(file.openSync());
}
