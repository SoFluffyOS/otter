import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_android_apps/l10n/l10n.dart';
import 'package:otter_android_apps/services/android_link.dart';
import 'package:otter_android_apps/services/app_window.dart';

/// An Android app in its window, with its touches, mouse and keys.
class AndroidWindowView extends StatefulWidget {
  const AndroidWindowView({super.key, required this.window});

  final AppWindow window;

  @override
  State<AndroidWindowView> createState() => _AndroidWindowViewState();
}

class _AndroidWindowViewState extends State<AndroidWindowView> {
  final _focus = FocusNode(debugLabel: 'Android app');

  /// The fingers that are down, in the order they came.
  final _fingers = <({int pointer, int id, Offset at})>[];

  /// The keys that are down in the app.
  final _held = <LogicalKeyboardKey, KeyEvent>{};

  WindowSurface? _surface;
  List<CaptionButton>? _published;

  AppWindow get _window => widget.window;
  AndroidLink get _link => _window.link;

  /// A notch of the wheel, in points.
  static const _notch = 100.0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final surface = WindowSurface.maybeOf(context);
    if (surface == _surface) return;
    _unpublish();
    _surface = surface;
    if (surface == null) return;
    final buttons = _published = [
      CaptionButton(
        icon: LucideIcons.arrowLeft,
        label: () => androidAppsL10n().androidBack,
        onPressed: _window.back,
        placement: CaptionPlacement.leading,
      ),
      CaptionButton(
        icon: LucideIcons.smartphone,
        label: () => androidAppsL10n().androidToPhone,
        onPressed: _window.toPhone,
        placement: CaptionPlacement.menu,
      ),
    ];
    // The title bar may be building right now.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_published, buttons)) {
        surface.captionButtons.value = buttons;
      }
    });
  }

  void _unpublish() {
    final surface = _surface;
    final mine = _published;
    _published = null;
    if (surface == null || mine == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      // Another view of the same surface may have put its own since.
      if (identical(surface.captionButtons.value, mine)) {
        surface.captionButtons.value = const [];
      }
    });
  }

  @override
  void dispose() {
    _unpublish();
    _releaseKeys();
    _focus.dispose();
    super.dispose();
  }

  // Keys.

  void _focusChanged() {
    if (!_focus.hasFocus) _releaseKeys();
  }

  /// Lets go of what is still down, whose release goes elsewhere.
  void _releaseKeys() {
    final display = _window.picture?.display;
    for (final event in _held.values) {
      if (display == null) break;
      _link.key(
        display,
        KeyUpEvent(
          physicalKey: event.physicalKey,
          logicalKey: event.logicalKey,
          timeStamp: event.timeStamp,
        ),
      );
    }
    _held.clear();
  }

  /// USB's page for the places on a real keyboard.
  static const _keyboardPage = 7;

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final display = _window.picture?.display;
    if (display == null) return KeyEventResult.ignored;
    if (event is KeyUpEvent) {
      if (_held.remove(event.logicalKey) == null) return KeyEventResult.ignored;
    } else {
      // The desktop's own shortcuts, such as the launcher's, work over an
      // app too.
      final keymap = KeymapScope.maybeOf(context);
      if (keymap?.lookup(DesktopKeymap.chord(event)) != null) {
        return KeyEventResult.ignored;
      }
      final character = event.character;
      final keys = HardwareKeyboard.instance;
      if (event.physicalKey.usbHidUsage >> 16 != _keyboardPage &&
          character != null &&
          character.runes.first >= 0x20 &&
          !keys.isControlPressed &&
          !keys.isAltPressed) {
        // From the phone's keyboard while Otter is on a monitor: Android
        // finds the keys that type it.
        _link.type(display, character);
        return KeyEventResult.handled;
      }
      _held[event.logicalKey] = event;
    }
    _link.key(display, event);
    return KeyEventResult.handled;
  }

  // Touches and the mouse.

  void _touch(TouchAction action, int index, PointerEvent event) {
    final display = _window.picture?.display;
    if (display == null) return;
    _link.touch(
      display,
      action,
      index: index,
      fingers: [
        for (final (pointer: _, :id, :at) in _fingers) (id: id, at: at),
      ],
      mouse: event.kind == PointerDeviceKind.mouse,
    );
  }

  Offset _pixels(PointerEvent event) => event.localPosition * _window.ratio;

  int _indexOf(PointerEvent event) =>
      _fingers.indexWhere((f) => f.pointer == event.pointer);

  void _down(PointerDownEvent event) {
    _focus.requestFocus();
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons & kSecondaryMouseButton != 0) {
      // As in Android's own desktop windows: the right button goes back.
      _window.back();
      return;
    }
    var id = 0;
    while (_fingers.any((f) => f.id == id)) {
      id++;
    }
    _fingers.add((pointer: event.pointer, id: id, at: _pixels(event)));
    _touch(
      _fingers.length == 1 ? TouchAction.down : TouchAction.pointerDown,
      _fingers.length - 1,
      event,
    );
  }

  void _move(PointerMoveEvent event) {
    final index = _indexOf(event);
    if (index < 0) return;
    final finger = _fingers[index];
    _fingers[index] = (
      pointer: finger.pointer,
      id: finger.id,
      at: _pixels(event),
    );
    _touch(TouchAction.move, 0, event);
  }

  void _up(PointerUpEvent event) {
    final index = _indexOf(event);
    if (index < 0) return;
    // Android counts the finger that goes as still there.
    _touch(
      _fingers.length == 1 ? TouchAction.up : TouchAction.pointerUp,
      index,
      event,
    );
    _fingers.removeAt(index);
  }

  void _cancel(PointerCancelEvent event) {
    if (_indexOf(event) < 0) return;
    _touch(TouchAction.cancel, 0, event);
    _fingers.clear();
  }

  void _signal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final display = _window.picture?.display;
    if (display == null) return;
    _link.scroll(
      display,
      _pixels(event),
      across: event.scrollDelta.dx / _notch,
      up: -event.scrollDelta.dy / _notch,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _window,
    builder: (context, _) => switch (_window.picture) {
      final picture? => Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _key,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _cancel,
          onPointerSignal: _signal,
          child: Texture(textureId: picture.texture),
        ),
      ),
      null => _Message(window: _window),
    },
  );
}

/// What is happening while there is no app to see.
class _Message extends StatelessWidget {
  const _Message({required this.window});

  final AppWindow window;

  @override
  Widget build(BuildContext context) {
    final l10n = context.androidAppsL10n;
    final name = window.app.name;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          switch (window.state) {
            AppWindowState.failed => l10n.androidNotOpened(name),
            AppWindowState.helperGone => l10n.androidHelperGone,
            _ => l10n.androidStarting(name),
          },
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: context.palette.secondaryText),
        ),
      ),
    );
  }
}
