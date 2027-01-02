import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_monitor/l10n/l10n.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/ui/widgets/keyboard_field.dart';
import 'package:otter_monitor/ui/widgets/touchpad_surface.dart';
import 'package:otter_monitor/view_models/view_models.dart';

/// The phone while Otter shows on a monitor: a touchpad, a keyboard, and
/// the controls the monitor's desktop needs.
class TouchpadPage extends StatefulWidget {
  const TouchpadPage({super.key, required this.monitor});

  final MonitorViewModel monitor;

  @override
  State<TouchpadPage> createState() => _TouchpadPageState();
}

class _TouchpadPageState extends State<TouchpadPage>
    with WidgetsBindingObserver {
  late final _touchpad = TouchpadViewModel(
    widget.monitor.link,
    widget.monitor.settings,
  );
  final _keyboard = FocusNode(debugLabel: 'Monitor keyboard');
  bool _touched = false;

  /// Whether the phone's keyboard shows. One plugged into the phone types
  /// without showing any.
  bool _keyboardUp = false;
  Timer? _asking;

  /// How long the keyboard has to show up after it was asked for.
  static const _patience = Duration(milliseconds: 400);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addEarlyKeyEventHandler(_key);
    widget.monitor.addListener(_settingsChanged);
    _keyboard.addListener(() => setState(() {}));
    _rest();
  }

  KeyEventResult _key(KeyEvent event) =>
      _touchpad.plugged.take(event, typing: _keyboard.hasFocus)
      ? KeyEventResult.handled
      : KeyEventResult.ignored;

  /// The monitor or another app has the keys now, and their releases.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _touchpad.plugged.release();
    switch (state) {
      // Out of sight, and lit when it comes back.
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _light();
        _resting?.cancel();
        _resting = null;
      // The monitor has the focus: the phone rests all the same.
      case AppLifecycleState.inactive || AppLifecycleState.resumed:
        if (_resting == null && !_dark) _rest();
      case AppLifecycleState.detached:
    }
  }

  void _settingsChanged() {
    _touchpad.settings = widget.monitor.settings;
    if (!widget.monitor.settings.darken) _light();
  }

  /// Whether the screen is black, after a while without a touch. It is a
  /// touchpad still, and the picture can't burn in.
  bool _dark = false;
  Timer? _resting;
  final _fingers = <int>{};

  static const _restsAfter = Duration(minutes: 1);

  /// Starts to wait for a while without a touch.
  void _rest() {
    _resting?.cancel();
    _resting = Timer(_restsAfter, () {
      // A phone's keyboard needs to be seen, and a screen reader's user finds
      // things by touching them.
      if (!widget.monitor.settings.darken ||
          _keyboard.hasFocus ||
          _fingers.isNotEmpty ||
          MediaQuery.accessibleNavigationOf(context)) {
        return _rest();
      }
      setState(() => _dark = true);
      widget.monitor.dim(on: true);
    });
  }

  void _light() {
    if (!_dark) return;
    setState(() => _dark = false);
    widget.monitor.dim(on: false);
  }

  void _down(PointerDownEvent event) {
    _fingers.add(event.pointer);
    _light();
  }

  void _up(PointerEvent event) {
    _fingers.remove(event.pointer);
    _rest();
  }

  @override
  void didChangeMetrics() {
    final up = View.of(context).viewInsets.bottom > 0;
    if (up != _keyboardUp) setState(() => _keyboardUp = up);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeEarlyKeyEventHandler(_key);
    _asking?.cancel();
    _resting?.cancel();
    if (_dark) widget.monitor.dim(on: false);
    widget.monitor.removeListener(_settingsChanged);
    _touchpad.dispose();
    _keyboard.dispose();
    super.dispose();
  }

  void _toggleKeyboard() {
    _asking?.cancel();
    if (!_keyboard.hasFocus) {
      _keyboard.requestFocus();
      // Android ignores the request when this very touch took the focus back
      // from the monitor, so ask again.
      _asking = Timer(_patience, () {
        if (_keyboard.hasFocus && !_keyboardUp) _showKeyboard();
      });
    } else if (_keyboardUp) {
      _keyboard.unfocus();
    } else {
      // Put away with Back, or a keyboard plugged into the phone keeps it
      // away: then this turns typing off.
      _showKeyboard();
      _asking = Timer(_patience, () {
        if (!_keyboardUp) _keyboard.unfocus();
      });
    }
  }

  void _showKeyboard() =>
      unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.show'));

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final monitor = widget.monitor;
    final l10n = context.monitorL10n;
    final name = monitor.open?.name;
    final taps = monitor.settings.tapToClick;
    Widget action(String label, IconData icon, VoidCallback onPressed) =>
        DesktopIconButton(
          label: label,
          icon: icon,
          size: 48,
          iconSize: 22,
          radius: 14,
          background: palette.titleBar,
          onPressed: onPressed,
        );
    final page = ColoredBox(
      color: palette.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                spacing: 4,
                children: [
                  Icon(LucideIcons.monitor, color: palette.primary, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name == null
                              ? l10n.monitorShowingUnnamed
                              : l10n.monitorShowingOn(name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          l10n.touchpadPhoneIsTouchpad,
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  DesktopIconButton(
                    label: l10n.touchpadUsePhone,
                    icon: LucideIcons.smartphone,
                    onPressed: monitor.usePhone,
                  ),
                  DesktopIconButton(
                    label: name == null
                        ? l10n.touchpadStopShowingUnnamed
                        : l10n.touchpadStopShowing(name),
                    icon: LucideIcons.monitorOff,
                    onPressed: monitor.close,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Expanded(
                      child: ClipRSuperellipse(
                        borderRadius: BorderRadius.circular(24),
                        child: TouchpadSurface(
                          gestures: _touchpad.gestures,
                          onTouch: () {
                            if (!_touched) setState(() => _touched = true);
                          },
                          child: Semantics(
                            excludeSemantics: true,
                            label: name == null
                                ? l10n.touchpadForUnnamed
                                : l10n.touchpadFor(name),
                            hint: taps
                                ? l10n.touchpadHintTap
                                : l10n.touchpadHintButtons,
                            child: ColoredBox(
                              color: palette.sidebar,
                              child: AnimatedOpacity(
                                opacity: _touched ? 0 : 1,
                                duration: const Duration(milliseconds: 300),
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      taps
                                          ? l10n.touchpadGuideTap
                                          : l10n.touchpadGuideButtons,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: palette.secondaryText,
                                        height: 1.6,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!taps) _TouchpadButtons(touchpad: _touchpad),
                  ],
                ),
              ),
            ),
            if (_keyboard.hasFocus || monitor.typing)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: KeyStrip(touchpad: _touchpad),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  action(
                    l10n.touchpadSearchApps,
                    LucideIcons.search,
                    () => monitor.runCommand('launcher'),
                  ),
                  action(
                    l10n.touchpadNextWindow,
                    LucideIcons.layers,
                    () => monitor.runCommand('cycle'),
                  ),
                  action(
                    _keyboardUp
                        ? l10n.touchpadHideKeyboard
                        : l10n.touchpadKeyboard,
                    _keyboardUp
                        ? LucideIcons.keyboardOff
                        : LucideIcons.keyboard,
                    _toggleKeyboard,
                  ),
                  action(
                    l10n.touchpadNotifications,
                    LucideIcons.bell,
                    () => monitor.runCommand('notifications'),
                  ),
                ],
              ),
            ),
            KeyboardField(touchpad: _touchpad, focus: _keyboard),
          ],
        ),
      ),
    );
    // The page keeps clear of the camera, and the dark doesn't.
    final view = View.of(context);
    final around = EdgeInsets.fromViewPadding(
      view.padding,
      view.devicePixelRatio,
    );
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          page,
          // All of it is the touchpad while it's dark, so no button that
          // can't be seen is pressed.
          Positioned(
            left: -around.left,
            top: -around.top,
            right: -around.right,
            bottom: -around.bottom,
            child: IgnorePointer(
              ignoring: !_dark,
              child: TouchpadSurface(
                gestures: _touchpad.gestures,
                dark: true,
                child: ExcludeSemantics(
                  child: AnimatedOpacity(
                    opacity: _dark ? 1 : 0,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : Duration(milliseconds: _dark ? 800 : 150),
                    child: const ColoredBox(color: Color(0xff000000)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A laptop's two buttons under the touchpad, for when a tap doesn't click.
/// Hold one and slide on the touchpad to drag.
class _TouchpadButtons extends StatelessWidget {
  const _TouchpadButtons({required this.touchpad});

  final TouchpadViewModel touchpad;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 64,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Expanded(
          child: _TouchpadButton(
            label: context.monitorL10n.touchpadClick,
            onDown: () => touchpad.press(PointerButton.primary),
            onUp: () => touchpad.release(PointerButton.primary),
          ),
        ),
        Expanded(
          child: _TouchpadButton(
            label: context.monitorL10n.touchpadRightClick,
            onDown: () => touchpad.press(PointerButton.secondary),
            onUp: () => touchpad.release(PointerButton.secondary),
          ),
        ),
      ],
    ),
  );
}

class _TouchpadButton extends StatefulWidget {
  const _TouchpadButton({
    required this.label,
    required this.onDown,
    required this.onUp,
  });

  final String label;
  final VoidCallback onDown, onUp;

  @override
  State<_TouchpadButton> createState() => _TouchpadButtonState();
}

class _TouchpadButtonState extends State<_TouchpadButton> {
  int? _pointer;

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    setState(() => _pointer = event.pointer);
    widget.onDown();
  }

  void _up(PointerEvent event) {
    if (event.pointer != _pointer) return;
    setState(() => _pointer = null);
    widget.onUp();
  }

  @override
  void dispose() {
    if (_pointer != null) widget.onUp();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      onTap: () {
        widget.onDown();
        widget.onUp();
      },
      child: Listener(
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          decoration: roundedDecoration(
            BorderRadius.circular(18),
            color: _pointer == null ? palette.sidebar : palette.selected,
          ),
          alignment: Alignment.center,
          child: Text(
            widget.label,
            style: TextStyle(color: palette.secondaryText, fontSize: 13),
          ),
        ),
      ),
    );
  }
}
