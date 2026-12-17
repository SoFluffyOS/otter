import 'dart:async';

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
    this.onPreferencesChanged,
    this.pointer,
    this.keyboard,
  });

  final MonitorLink link;
  final Widget child;

  /// Runs the desktop command with this id, such as `launcher`.
  final ValueChanged<String>? onCommand;

  /// The phone saved the shared preferences: read them again.
  final VoidCallback? onPreferencesChanged;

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

  void _apply(MonitorMessage message) {
    switch (message) {
      case PointerMoved(:final dx, :final dy):
        _pointer.moveBy(dx, dy);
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
      case CommandRequested(:final command):
        widget.onCommand?.call(command);
      case PreferencesChanged():
        widget.onPreferencesChanged?.call();
      case MonitorSettingsChanged() || MonitorState():
        // The Monitor page in Settings reads new settings itself, and the
        // phone has no state to tell.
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
