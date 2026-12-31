import 'dart:async';

import 'package:otter_display/otter_display.dart';
import 'package:otter_monitor/models/monitor_message.dart';

/// [MonitorMessage]s over a [DisplayService]: the line between the
/// touchpad's engine and the desktop's. Pointer moves and scrolls that come faster
/// than a frame are added up and sent as one.
class MonitorLink {
  MonitorLink(this._service, {this.frame = const Duration(milliseconds: 8)});

  final DisplayService _service;

  /// How long moves are gathered before they go.
  final Duration frame;

  double _moveX = 0, _moveY = 0, _scrollX = 0, _scrollY = 0;
  Timer? _flush;

  /// What the other engine says, in messages this version knows.
  Stream<MonitorMessage> get messages => _service.messages
      .map(MonitorMessage.decode)
      .where((m) => m != null)
      .cast();

  void send(MonitorMessage message) {
    switch (message) {
      case PointerMoved(:final dx, :final dy):
        _moveX += dx;
        _moveY += dy;
        _flush ??= Timer(frame, flush);
      case PointerScrolled(:final dx, :final dy):
        _scrollX += dx;
        _scrollY += dy;
        _flush ??= Timer(frame, flush);
      default:
        // Anything else keeps its order behind the moves before it.
        flush();
        unawaited(_service.send(message.encode()));
    }
  }

  /// Sends the moves gathered so far.
  void flush() {
    _flush?.cancel();
    _flush = null;
    if (_moveX != 0 || _moveY != 0) {
      unawaited(_service.send(PointerMoved(_moveX, _moveY).encode()));
      _moveX = _moveY = 0;
    }
    if (_scrollX != 0 || _scrollY != 0) {
      unawaited(_service.send(PointerScrolled(_scrollX, _scrollY).encode()));
      _scrollX = _scrollY = 0;
    }
  }

  void dispose() => flush();
}
