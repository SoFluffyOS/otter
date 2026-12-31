import 'package:flutter/services.dart';
import 'package:otter_monitor/models/monitor_message.dart';

/// The keys of a real keyboard that Android gives the phone while the phone
/// is the touchpad: it sends them to the screen that was touched last. The
/// monitor gets them as they are.
class PluggedKeys {
  PluggedKeys(this._send);

  final void Function(MonitorMessage message) _send;

  /// The keys the monitor was told are down, by their place.
  final _down = <PhysicalKeyboardKey, LogicalKeyboardKey>{};

  /// Passes [event] on, and whether it did. While [typing], what makes text
  /// stays with the phone's own field, whose input method may put letters
  /// together.
  bool take(KeyEvent event, {required bool typing}) {
    final place = event.physicalKey;
    if (event is KeyUpEvent) {
      final key = _down.remove(place);
      if (key == null) return false;
      _tell(KeyPhase.up, place, key);
      return true;
    }
    if (!_isOnKeyboard(place) || (typing && _makesText(event))) return false;
    final repeat = _down.containsKey(place);
    final key = _down[place] ??= event.logicalKey;
    _tell(
      repeat ? KeyPhase.repeat : KeyPhase.down,
      place,
      key,
      character: event.character,
    );
    return true;
  }

  /// Lets go of every key: the phone won't hear when they come up.
  void release() {
    final down = {..._down};
    _down.clear();
    for (final MapEntry(:key, :value) in down.entries) {
      _tell(KeyPhase.up, key, value);
    }
  }

  void _tell(
    KeyPhase phase,
    PhysicalKeyboardKey place,
    LogicalKeyboardKey key, {
    String? character,
  }) => _send(
    KeyChanged(
      phase,
      place: place.usbHidUsage,
      key: key.keyId,
      character: character,
    ),
  );

  /// Whether [place] is on a real keyboard. An on-screen one's keys have no
  /// place, and the volume is the phone's.
  static bool _isOnKeyboard(PhysicalKeyboardKey place) =>
      place.usbHidUsage >> 16 == 7 &&
      place != PhysicalKeyboardKey.audioVolumeUp &&
      place != PhysicalKeyboardKey.audioVolumeDown &&
      place != PhysicalKeyboardKey.audioVolumeMute;

  static bool _makesText(KeyEvent event) =>
      typedBy(event) != null ||
      !HardwareKeyboard.instance.isControlPressed &&
          (event.logicalKey == LogicalKeyboardKey.backspace ||
              event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter);
}

/// The text [event] types, or null for none, as for a shortcut.
String? typedBy(KeyEvent event) {
  final character = event.character;
  if (character == null ||
      character.isEmpty ||
      character.codeUnitAt(0) < 0x20 ||
      character.codeUnitAt(0) == 0x7f) {
    return null;
  }
  final keys = HardwareKeyboard.instance;
  final chord =
      keys.isControlPressed ||
      keys.isMetaPressed ||
      // The right one makes letters on many keyboards.
      keys.isLogicalKeyPressed(LogicalKeyboardKey.altLeft);
  return chord ? null : character;
}
