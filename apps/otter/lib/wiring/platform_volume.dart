import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// How loud the phone plays music, videos and games, on its speaker or on
/// what is plugged into it. At a monitor, the phone's own buttons are out of
/// reach.
class PlatformVolume extends ChangeNotifier
    implements MutableSound, RoutedSound {
  PlatformVolume._();

  static const _channel = MethodChannel('dev.sofluffy.otter/volume');

  /// Null where the system has no volume to change.
  static Future<PlatformVolume?> forPlatform() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    final volume = PlatformVolume._();
    try {
      volume._take(await _channel.invokeMapMethod<String, Object?>('read'));
    } on PlatformException {
      // Checked below: it told nothing.
    } on MissingPluginException {
      // The same.
    }
    if (volume._most == 0) {
      volume.dispose();
      return null;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') {
        volume._take((call.arguments as Map?)?.cast<String, Object?>());
      }
    });
    return volume;
  }

  int _level = 0, _most = 0;
  bool _muted = false, _choice = false, _disposed = false;

  /// Where the slider was left, between two of the phone's steps.
  double? _wanted;

  /// The newest change on its way, and the one to make after it. A slider
  /// asks for many more than the phone can make.
  bool _busy = false;
  int? _next;

  @override
  double get volume => _muted ? 0 : _wanted ?? _level / _most;

  @override
  void setVolume(double volume) {
    final wanted = volume.clamp(0.0, 1.0);
    final level = (wanted * _most).round();
    final changes = _muted || level != (_next ?? _level);
    _muted = false;
    // All the way down is silent, and shows as that.
    _wanted = level == 0 ? 0 : wanted;
    notifyListeners();
    if (!changes) return;
    _next = level;
    if (!_busy) unawaited(_send());
  }

  Future<void> _send() async {
    _busy = true;
    for (var level = _next; level != null; level = _next) {
      _level = level;
      final told = await _call('set', level);
      if (_next != level) continue;
      _next = null;
      // Less, when Android spares the ears of someone with headphones.
      _take(told);
    }
    _busy = false;
  }

  @override
  bool get muted => _muted || _level == 0;

  @override
  void setMuted(bool muted) => unawaited(_call('mute', muted).then(_take));

  @override
  VoidCallback? get chooseOutput => _choice ? () => unawaited(_choose()) : null;

  Future<void> _choose() async {
    try {
      await _channel.invokeMethod<bool>('choose');
    } on PlatformException {
      // A phone without the list after all.
    }
  }

  Future<Map<String, Object?>?> _call(String method, Object argument) async {
    try {
      return await _channel.invokeMapMethod<String, Object?>(method, argument);
    } on PlatformException {
      // It stays as it is.
      return null;
    }
  }

  void _take(Map<String, Object?>? told) {
    if (_disposed) return;
    if (told
        case {
          'level': final int level,
          'most': final int most,
          'muted': final bool muted,
          'choice': final bool choice,
        }
        when most > 0) {
      if (choice != _choice) {
        _choice = choice;
        notifyListeners();
      }
      // News from before the slider went on.
      if (_next != null) return;
      if (_wanted case final wanted? when (wanted * most).round() != level) {
        _wanted = null;
      }
      _level = level;
      _most = most;
      _muted = muted;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _channel.setMethodCallHandler(null);
    super.dispose();
  }

  /// It always plays where the phone sends it.
  @override
  bool? get playsHere => null;

  @override
  void setPlaysHere(bool here) {}
}
