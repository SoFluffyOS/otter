import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A keyboard's keys for play, next and so on, for what the desktop plays.
/// They come here before the window in front: a player there that took them
/// too would play and pause at once. While nothing plays they pass, for that
/// window or the phone's own player.
class MediaKeys {
  MediaKeys(this.media) {
    FocusManager.instance.addEarlyKeyEventHandler(_key);
  }

  final MediaProvider media;

  /// Those held since they did something here.
  final _held = <PhysicalKeyboardKey>{};

  KeyEventResult _key(KeyEvent event) {
    if (event is! KeyDownEvent) {
      final ours = event is KeyUpEvent
          ? _held.remove(event.physicalKey)
          : _held.contains(event.physicalKey);
      return ours ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    final now = media.nowPlaying;
    if (now == null) return KeyEventResult.ignored;
    final toggle = now.playing ? media.pause : media.play;
    final action = switch (event.logicalKey) {
      LogicalKeyboardKey.mediaPlayPause => toggle,
      LogicalKeyboardKey.mediaPlay => media.play,
      LogicalKeyboardKey.mediaPause ||
      LogicalKeyboardKey.mediaStop => media.pause,
      LogicalKeyboardKey.mediaTrackNext => media.next,
      LogicalKeyboardKey.mediaTrackPrevious => media.previous,
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    _held.add(event.physicalKey);
    action();
    return KeyEventResult.handled;
  }

  void dispose() => FocusManager.instance.removeEarlyKeyEventHandler(_key);
}
