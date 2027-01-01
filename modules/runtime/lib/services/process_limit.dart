import 'dart:async';

import 'package:flutter/foundation.dart';

/// Android's limit on the processes an app starts beside its own: past
/// [allowed] of them, over all apps, it kills some. A program in Debian ends
/// then without saving. The person can turn the limit off in Developer
/// options.
class ProcessLimit extends ChangeNotifier {
  ProcessLimit({
    required this.read,
    required this.count,
    required this.openOptions,
  });

  /// Whether the device limits them now.
  final Future<bool> Function() read;

  /// How many run beside Otter's own.
  final Future<int> Function() count;

  /// Opens the page of Android's settings with the switch.
  final Future<void> Function() openOptions;

  /// What Android allows.
  static const allowed = 32;

  /// From this many on, one more browser is too many.
  static const many = 24;

  static const _every = Duration(seconds: 15);

  Timer? _timer;
  bool _disposed = false;

  /// Whether the limit is on. False until it's read, and where there is none.
  bool get on => _on;
  bool _on = false;

  /// Whether so many run that Android may soon kill some.
  bool get near => _on && _count >= many;
  int _count = 0;

  /// Android has killed a program of Otter's, which only it does.
  bool get killed => _on && _killed;
  bool _killed = false;

  /// Looks now, and every while from now on.
  void start() {
    _timer ??= Timer.periodic(_every, (_) => unawaited(check()));
    unawaited(check());
  }

  Future<void> check() async {
    final on = await read();
    final count = on ? await this.count() : 0;
    if (_disposed) return;
    final was = (_on, near);
    _on = on;
    _count = count;
    if (was != (_on, near)) notifyListeners();
  }

  /// A program ended with exit code [code].
  void ended(int code) {
    // By signal 9, which Otter doesn't send to these.
    if (code != -9 || _killed) return;
    _killed = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
