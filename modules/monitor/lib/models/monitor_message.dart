import 'dart:convert';

import 'package:otter_monitor/models/monitor_key.dart';
import 'package:otter_monitor/models/pointer_button.dart';

/// What the touchpad's engine and the desktop's tell each other. Each message
/// is one small JSON object; one the other side doesn't know is dropped, so
/// either side can be newer.
sealed class MonitorMessage {
  const MonitorMessage();

  /// The message in [text], or null when it is not one this version knows.
  static MonitorMessage? decode(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (json is! Map<String, Object?>) return null;
    final map = json;
    double number(String key) => switch (map[key]) {
      final num n => n.toDouble(),
      _ => 0,
    };
    return switch (json['t']) {
      'move' => PointerMoved(number('x'), number('y')),
      'scroll' => PointerScrolled(number('x'), number('y')),
      'press' => _button(json, ButtonPressed.new),
      'release' => _button(json, ButtonReleased.new),
      'click' => _button(json, ButtonClicked.new),
      'text' => TextTyped(
        deleted: switch (json['d']) {
          final int d when d >= 0 => d,
          _ => 0,
        },
        inserted: switch (json['i']) {
          final String i => i,
          _ => '',
        },
      ),
      'key' => switch (MonitorKey.values.asNameMap()[json['k']]) {
        final key? => KeyPressed(key),
        null => null,
      },
      'stroke' => switch ((
        KeyPhase.values.asNameMap()[json['e']],
        json['p'],
        json['k'],
      )) {
        (final phase?, final int place, final int key) => KeyChanged(
          phase,
          place: place,
          key: key,
          character: switch (json['c']) {
            final String c => c,
            _ => null,
          },
        ),
        _ => null,
      },
      'command' => switch (json['c']) {
        final String id => CommandRequested(id),
        _ => null,
      },
      'state' => MonitorState(
        width: number('w'),
        height: number('h'),
        typing: json['typing'] == true,
      ),
      'state?' => const StateRequested(),
      'return' => const ReturnRequested(),
      'preferences' => const PreferencesChanged(),
      'monitor_settings' => const MonitorSettingsChanged(),
      _ => null,
    };
  }

  static MonitorMessage? _button(
    Map<String, Object?> json,
    MonitorMessage Function(PointerButton) make,
  ) => switch (PointerButton.values.asNameMap()[json['b']]) {
    final button? => make(button),
    null => null,
  };

  Map<String, Object> toJson();

  String encode() => jsonEncode(toJson());
}

/// The phone's finger moved the pointer by [dx], [dy] logical pixels.
final class PointerMoved extends MonitorMessage {
  const PointerMoved(this.dx, this.dy);
  final double dx, dy;
  @override
  Map<String, Object> toJson() => {'t': 'move', 'x': dx, 'y': dy};
}

/// Two fingers scrolled by [dx], [dy] logical pixels.
final class PointerScrolled extends MonitorMessage {
  const PointerScrolled(this.dx, this.dy);
  final double dx, dy;
  @override
  Map<String, Object> toJson() => {'t': 'scroll', 'x': dx, 'y': dy};
}

final class ButtonPressed extends MonitorMessage {
  const ButtonPressed(this.button);
  final PointerButton button;
  @override
  Map<String, Object> toJson() => {'t': 'press', 'b': button.name};
}

final class ButtonReleased extends MonitorMessage {
  const ButtonReleased(this.button);
  final PointerButton button;
  @override
  Map<String, Object> toJson() => {'t': 'release', 'b': button.name};
}

/// A press and release where the pointer is.
final class ButtonClicked extends MonitorMessage {
  const ButtonClicked(this.button);
  final PointerButton button;
  @override
  Map<String, Object> toJson() => {'t': 'click', 'b': button.name};
}

/// [deleted] characters went before the caret, then [inserted] was typed.
final class TextTyped extends MonitorMessage {
  const TextTyped({required this.deleted, required this.inserted});
  final int deleted;
  final String inserted;
  @override
  Map<String, Object> toJson() => {'t': 'text', 'd': deleted, 'i': inserted};
}

final class KeyPressed extends MonitorMessage {
  const KeyPressed(this.key);
  final MonitorKey key;
  @override
  Map<String, Object> toJson() => {'t': 'key', 'k': key.name};
}

enum KeyPhase { down, repeat, up }

/// A key of a real keyboard went down or up while the phone had the keys.
final class KeyChanged extends MonitorMessage {
  const KeyChanged(
    this.phase, {
    required this.place,
    required this.key,
    this.character,
  });

  final KeyPhase phase;

  /// Where it is on a keyboard, as a USB usage.
  final int place;

  /// What it means, as Flutter's logical key id.
  final int key;

  /// What it types, if anything.
  final String? character;

  @override
  Map<String, Object> toJson() => {
    't': 'stroke',
    'e': phase.name,
    'p': place,
    'k': key,
    'c': ?character,
  };
}

/// Run the desktop command with this id on the monitor, such as the
/// launcher or the window switcher.
final class CommandRequested extends MonitorMessage {
  const CommandRequested(this.command);
  final String command;
  @override
  Map<String, Object> toJson() => {'t': 'command', 'c': command};
}

/// The monitor's size in logical pixels, and whether a text field there
/// waits for typing.
final class MonitorState extends MonitorMessage {
  const MonitorState({
    required this.width,
    required this.height,
    required this.typing,
  });
  final double width, height;
  final bool typing;
  @override
  Map<String, Object> toJson() => {
    't': 'state',
    'w': width,
    'h': height,
    'typing': typing,
  };
}

/// The touchpad just started and asks for the [MonitorState].
final class StateRequested extends MonitorMessage {
  const StateRequested();
  @override
  Map<String, Object> toJson() => {'t': 'state?'};
}

/// The touchpad asks the desktop to come back to the phone.
final class ReturnRequested extends MonitorMessage {
  const ReturnRequested();
  @override
  Map<String, Object> toJson() => {'t': 'return'};
}

/// The shared desktop preferences were saved: read them again.
final class PreferencesChanged extends MonitorMessage {
  const PreferencesChanged();
  @override
  Map<String, Object> toJson() => {'t': 'preferences'};
}

/// The monitor settings were saved: read them again.
final class MonitorSettingsChanged extends MonitorMessage {
  const MonitorSettingsChanged();
  @override
  Map<String, Object> toJson() => {'t': 'monitor_settings'};
}
