import 'dart:convert';

import 'package:flutter/foundation.dart';

/// How Otter uses a monitor, and how the phone's touchpad feels.
@immutable
class MonitorSettings {
  const MonitorSettings({
    this.autoOpen = true,
    this.speed = 1,
    this.naturalScroll = true,
    this.tapToClick = true,
    this.darken = true,
    this.ownWallpaper = false,
  });

  /// The touchpad speeds to choose from.
  static const speeds = [.5, .75, 1.0, 1.5, 2.0];

  /// Whether Otter opens on a monitor as soon as one is attached.
  final bool autoOpen;

  /// How far the pointer goes for a finger's move: 1 is normal.
  final double speed;

  /// Whether content follows the fingers, as on a phone, rather than the
  /// scroll bar, as with a mouse wheel.
  final bool naturalScroll;

  /// Whether a tap clicks. Without it, the touchpad shows Click and
  /// Right-click buttons below it.
  final bool tapToClick;

  /// Whether the phone's screen goes dark while nobody touches it.
  final bool darken;

  /// Whether the monitor has a wallpaper of its own.
  final bool ownWallpaper;

  MonitorSettings copyWith({
    bool? autoOpen,
    double? speed,
    bool? naturalScroll,
    bool? tapToClick,
    bool? darken,
    bool? ownWallpaper,
  }) => MonitorSettings(
    autoOpen: autoOpen ?? this.autoOpen,
    speed: speed ?? this.speed,
    naturalScroll: naturalScroll ?? this.naturalScroll,
    tapToClick: tapToClick ?? this.tapToClick,
    darken: darken ?? this.darken,
    ownWallpaper: ownWallpaper ?? this.ownWallpaper,
  );

  /// Settings from [snapshot]; anything missing or odd keeps its default.
  factory MonitorSettings.decode(String? snapshot) {
    const fallback = MonitorSettings();
    if (snapshot == null) return fallback;
    final Object? json;
    try {
      json = jsonDecode(snapshot);
    } on FormatException {
      return fallback;
    }
    if (json is! Map<String, Object?>) return fallback;
    return MonitorSettings(
      autoOpen: switch (json['auto_open']) {
        final bool b => b,
        _ => fallback.autoOpen,
      },
      speed: switch (json['speed']) {
        final num n when speeds.contains(n.toDouble()) => n.toDouble(),
        _ => fallback.speed,
      },
      naturalScroll: switch (json['natural_scroll']) {
        final bool b => b,
        _ => fallback.naturalScroll,
      },
      tapToClick: switch (json['tap_to_click']) {
        final bool b => b,
        _ => fallback.tapToClick,
      },
      darken: switch (json['darken']) {
        final bool b => b,
        _ => fallback.darken,
      },
      ownWallpaper: switch (json['own_wallpaper']) {
        final bool b => b,
        _ => fallback.ownWallpaper,
      },
    );
  }

  String encode() => jsonEncode({
    'auto_open': autoOpen,
    'speed': speed,
    'natural_scroll': naturalScroll,
    'tap_to_click': tapToClick,
    'darken': darken,
    'own_wallpaper': ownWallpaper,
  });

  @override
  bool operator ==(Object other) =>
      other is MonitorSettings &&
      other.autoOpen == autoOpen &&
      other.speed == speed &&
      other.naturalScroll == naturalScroll &&
      other.tapToClick == tapToClick &&
      other.darken == darken &&
      other.ownWallpaper == ownWallpaper;

  @override
  int get hashCode => Object.hash(
    autoOpen,
    speed,
    naturalScroll,
    tapToClick,
    darken,
    ownWallpaper,
  );
}
