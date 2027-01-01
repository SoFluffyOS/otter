import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:fluffy_game_controls/fluffy_game_controls.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_android_apps/l10n/l10n.dart';
import 'package:otter_android_apps/services/android_link.dart';
import 'package:otter_android_apps/services/app_fingers.dart';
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

  /// The keys that are down in the app.
  final _held = <LogicalKeyboardKey, KeyEvent>{};

  WindowSurface? _surface;
  List<CaptionButton>? _published;

  AppWindow get _window => widget.window;
  AndroidLink get _link => _window.link;
  AppFingers get _fingers => _window.fingers;
  GameControls get _controls => _window.controls;

  /// A notch of the wheel, in points.
  static const _notch = 100.0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
    _controls.addListener(_controlsChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final surface = WindowSurface.maybeOf(context);
    if (surface == _surface) return;
    _unpublish();
    _surface = surface;
    surface?.claimsKey = _claimsKey;
    _publish();
  }

  void _publish() {
    final surface = _surface;
    if (surface == null) return;
    final controls = _controls;
    final buttons = _published = [
      CaptionButton(
        icon: LucideIcons.arrowLeft,
        label: () => androidAppsL10n().androidBack,
        onPressed: _window.back,
        placement: CaptionPlacement.leading,
      ),
      if (!controls.layout.isEmpty && !controls.editing)
        CaptionButton(
          icon: LucideIcons.gamepad2,
          label: () => controls.playing
              ? gameControlsL10n().gameControlsOff
              : gameControlsL10n().gameControlsOn,
          onPressed: controls.toggle,
          selected: controls.playing,
        ),
      // Without that, Android would give the game every key after a touch.
      if (_link.canBeAlone && !controls.editing)
        CaptionButton(
          icon: LucideIcons.gamepad2,
          label: () => gameControlsL10n().gameControls,
          onPressed: controls.edit,
          placement: CaptionPlacement.menu,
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

  /// What of the controls the title bar shows.
  (bool, bool, bool)? _shown;

  void _controlsChanged() {
    if (_controls.editing) _releaseKeys();
    final now = (
      _controls.layout.isEmpty,
      _controls.playing,
      _controls.editing,
    );
    if (now == _shown) return;
    _shown = now;
    _publish();
  }

  bool _claimsKey(KeyEvent event) =>
      _focus.hasFocus && _window.picture != null && _controls.claims(event);

  void _unpublish() {
    final surface = _surface;
    final mine = _published;
    _published = null;
    if (surface?.claimsKey == _claimsKey) surface?.claimsKey = null;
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
    _controls
      ..removeListener(_controlsChanged)
      ..liftAll();
    _focus.dispose();
    super.dispose();
  }

  // Keys.

  void _focusChanged() {
    if (_focus.hasFocus) return;
    _releaseKeys();
    _controls.liftAll();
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
    if (_controls.keyEvent(event) case final played?) return played;
    if (event is KeyUpEvent) {
      if (_held.remove(event.logicalKey) == null) return KeyEventResult.ignored;
    } else {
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

  /// Presses the keys that paste in every app.
  void _paste() {
    final display = _window.picture?.display;
    if (display == null) return;
    const control = (
      PhysicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.controlLeft,
    );
    const v = (PhysicalKeyboardKey.keyV, LogicalKeyboardKey.keyV);
    for (final (physical, logical) in [control, v]) {
      _link.key(
        display,
        KeyDownEvent(
          physicalKey: physical,
          logicalKey: logical,
          timeStamp: Duration.zero,
        ),
      );
    }
    for (final (physical, logical) in [v, control]) {
      _link.key(
        display,
        KeyUpEvent(
          physicalKey: physical,
          logicalKey: logical,
          timeStamp: Duration.zero,
        ),
      );
    }
  }

  // Touches and the mouse.

  Offset _pixels(PointerEvent event) => event.localPosition * _window.ratio;

  /// Whether the app hears of a mouse. A game played with keys only hears of
  /// fingers, as Android drops them where a mouse joins in.
  bool _isMouse(PointerEvent event) =>
      event.kind == PointerDeviceKind.mouse && !_controls.playing;

  void _down(PointerDownEvent event) {
    _focus.requestFocus();
    if (event.kind == PointerDeviceKind.mouse) {
      const back = kSecondaryMouseButton | kBackMouseButton;
      // As in Android's own desktop windows: the right button goes back.
      if (event.buttons & back != 0) return _window.back();
      // Android's apps have nothing for it.
      if (event.buttons == kForwardMouseButton) return;
    }
    _fingers.down(event.pointer, _pixels(event), mouse: _isMouse(event));
  }

  void _move(PointerMoveEvent event) =>
      _fingers.move(event.pointer, _pixels(event), mouse: _isMouse(event));

  void _up(PointerUpEvent event) =>
      _fingers.up(event.pointer, mouse: _isMouse(event));

  void _cancel(PointerCancelEvent event) =>
      _fingers.cancel(event.pointer, mouse: _isMouse(event));

  void _signal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final display = _window.picture?.display;
    if (display == null || (_controls.playing && !_fingers.isEmpty)) return;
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
      final picture? => Actions(
        actions: {
          // From the history of what was copied.
          PasteTextIntent: CallbackAction<PasteTextIntent>(
            onInvoke: (_) => _paste(),
          ),
        },
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _key,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: _up,
                onPointerCancel: _cancel,
                onPointerSignal: _signal,
                child: Texture(textureId: picture.texture),
              ),
              GameControlsLayer(controls: _controls, focusNode: _focus),
            ],
          ),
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
