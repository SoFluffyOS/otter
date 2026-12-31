import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/services.dart';
import 'package:otter_monitor/ui/widgets/monitor_cursor.dart';

/// The monitor's desktop, driven from the phone: the pointer the touchpad
/// moves, typing from the phone's keyboard, and desktop commands.
class MonitorFrame extends StatefulWidget {
  const MonitorFrame({
    super.key,
    required this.link,
    required this.child,
    this.onCommand,
    this.mouseHeld,
    this.pointer,
    this.keyboard,
  });

  final MonitorLink link;
  final Widget child;

  /// Runs the desktop command with this id, such as `launcher`.
  final ValueChanged<String>? onCommand;

  /// Whether a game in the desktop holds the mouse, if any can.
  final ValueListenable<bool>? mouseHeld;

  /// The pointer and keyboard to use; made here when null.
  final RemotePointer? pointer;
  final RemoteKeyboard? keyboard;

  @override
  State<MonitorFrame> createState() => _MonitorFrameState();
}

class _MonitorFrameState extends State<MonitorFrame> {
  late final RemotePointer _pointer = widget.pointer ?? RemotePointer();
  late final RemoteKeyboard _keyboard = widget.keyboard ?? RemoteKeyboard();
  StreamSubscription<MonitorMessage>? _messages;
  MonitorState? _told;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _keyboard
      ..install()
      ..addListener(_tell);
    _messages = widget.link.messages.listen(_apply);
  }

  /// How much further a finger on the touchpad moves the mouse that a game
  /// holds. One swipe across the phone then turns the view about a quarter
  /// of the way around, as with a mouse on a desk.
  static const _turnSpeed = 3.0;

  void _apply(MonitorMessage message) {
    switch (message) {
      case PointerMoved(:final dx, :final dy):
        final held = widget.mouseHeld?.value ?? false;
        final speed = held ? _turnSpeed : 1.0;
        _pointer
          ..held = held
          ..moveBy(dx * speed, dy * speed);
      case PointerScrolled(:final dx, :final dy):
        _pointer.scroll(dx, dy);
      case ButtonPressed(:final button):
        _pointer.press(button);
      case ButtonReleased(:final button):
        _pointer.release(button);
      case ButtonClicked(:final button):
        _pointer.click(button);
      case TextTyped(:final deleted, :final inserted):
        _keyboard.type(deleted: deleted, inserted: inserted);
      case KeyPressed(:final key):
        _keyboard.press(key);
      case KeyChanged():
        _keyboard.change(message);
      case CommandRequested(:final command):
        widget.onCommand?.call(command);
      case StateRequested():
        _told = null;
        _tell();
      case ReturnRequested() ||
          PreferencesChanged() ||
          MonitorSettingsChanged() ||
          MonitorState():
        // Not for the frame: the monitor's view model and the desktop
        // listen for these.
        break;
    }
  }

  /// Tells the phone the monitor's size and whether a field waits for
  /// typing, when either changes.
  void _tell() {
    final state = MonitorState(
      width: _size.width,
      height: _size.height,
      typing: _keyboard.typing,
    );
    final told = _told;
    if (told != null &&
        told.width == state.width &&
        told.height == state.height &&
        told.typing == state.typing) {
      return;
    }
    _told = state;
    widget.link.send(state);
  }

  @override
  void dispose() {
    unawaited(_messages?.cancel());
    _keyboard.removeListener(_tell);
    if (widget.keyboard == null) _keyboard.dispose();
    if (widget.pointer == null) _pointer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      if (size != _size) {
        _size = size;
        _pointer.bounds = size;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _tell();
        });
      }
      return Stack(
        children: [
          Positioned.fill(child: widget.child),
          ListenableBuilder(
            listenable: _pointer,
            builder: (context, _) => MonitorCursor(position: _pointer.position),
          ),
        ],
      );
    },
  );
}
