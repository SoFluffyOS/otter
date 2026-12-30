import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:otter_windows_apps/services/host_messages.dart';
import 'package:wayland_server/wayland_server.dart' show Fd, Transport;

/// Opens a connection to the engine. Throws while there's nobody to answer.
typedef LinkConnect = Future<Transport> Function();

/// One connection to the engine: for the whole of Windows, or for the
/// picture and input of one window. Lines sent before it's connected wait.
class WindowsLink {
  /// Connects, trying again while the engine starts. [hello] says what the
  /// link is for and goes first. [onMessage] gets what the engine says,
  /// with the shared memory that came with a [HostFrame], to close when
  /// it's done with. [onLost] is called once when the engine hangs up.
  WindowsLink(
    this._connect, {
    required String hello,
    required this.onMessage,
    this.onLost,
    this.retry = const Duration(milliseconds: 50),
  }) {
    _waiting.add(hello);
    unawaited(_open());
  }

  final LinkConnect _connect;
  final void Function(HostMessage message, Fd? memory) onMessage;
  final void Function()? onLost;
  final Duration retry;

  final _waiting = <String>[];
  Transport? _transport;
  bool _closed = false;

  /// The start of a line whose end hasn't come yet.
  final _line = BytesBuilder();

  /// Memory whose line hasn't come yet.
  final _memory = Queue<Fd>();

  Future<void> _open() async {
    while (!_closed) {
      final Transport transport;
      try {
        transport = await _connect();
      } on Exception {
        await Future<void>.delayed(retry);
        continue;
      }
      if (_closed) {
        transport.close();
        return;
      }
      _transport = transport..start(_take, _lost);
      if (_waiting.isNotEmpty) _write(_waiting.join('\n'));
      _waiting.clear();
      return;
    }
  }

  void _lost() {
    if (_closed) return;
    close();
    onLost?.call();
  }

  void _take(Uint8List bytes, List<Fd> fds) {
    _memory.addAll(fds);
    var from = 0;
    while (!_closed) {
      final end = bytes.indexOf(0x0a, from);
      if (end < 0) break;
      _line.add(Uint8List.sublistView(bytes, from, end));
      from = end + 1;
      _read(utf8.decode(_line.takeBytes(), allowMalformed: true));
    }
    if (!_closed) _line.add(Uint8List.sublistView(bytes, from));
  }

  void _read(String line) {
    final message = parseHostMessage(line);
    // Every line about a picture brings its memory, read or not.
    final memory = line.startsWith('f ') && _memory.isNotEmpty
        ? _memory.removeFirst()
        : null;
    if (message == null) {
      memory?.close();
    } else {
      onMessage(message, memory);
    }
  }

  /// Sends [line], which has no line break in it.
  void send(String line) {
    if (_closed) return;
    if (_transport == null) {
      _waiting.add(line);
    } else {
      _write(line);
    }
  }

  void _write(String lines) => _transport!.send(utf8.encode('$lines\n'), []);

  /// Hangs up.
  void close() {
    if (_closed) return;
    _closed = true;
    _waiting.clear();
    _transport?.close();
    for (final memory in _memory) {
      memory.close();
    }
    _memory.clear();
  }
}
