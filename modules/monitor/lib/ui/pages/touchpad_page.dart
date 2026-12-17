import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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

class _TouchpadPageState extends State<TouchpadPage> {
  late final _touchpad = TouchpadViewModel(
    widget.monitor.link,
    widget.monitor.settings,
  );
  final _keyboard = FocusNode(debugLabel: 'Monitor keyboard');
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    widget.monitor.addListener(_settingsChanged);
    _keyboard.addListener(() => setState(() {}));
  }

  void _settingsChanged() => _touchpad.settings = widget.monitor.settings;

  @override
  void dispose() {
    widget.monitor.removeListener(_settingsChanged);
    _touchpad.dispose();
    _keyboard.dispose();
    super.dispose();
  }

  void _toggleKeyboard() {
    if (_keyboard.hasFocus) {
      _keyboard.unfocus();
      return;
    }
    _keyboard.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final monitor = widget.monitor;
    final name = monitor.open?.name ?? 'the monitor';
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
    return ColoredBox(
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
                          'Otter is on $name',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Your phone is its touchpad',
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  DesktopIconButton(
                    label: 'Use the phone',
                    icon: LucideIcons.smartphone,
                    onPressed: monitor.usePhone,
                  ),
                  DesktopIconButton(
                    label: 'Stop showing on $name',
                    icon: LucideIcons.monitorOff,
                    onPressed: monitor.close,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ClipRSuperellipse(
                  borderRadius: BorderRadius.circular(24),
                  child: TouchpadSurface(
                    gestures: _touchpad.gestures,
                    onTouch: () {
                      if (!_touched) setState(() => _touched = true);
                    },
                    child: Semantics(
                      excludeSemantics: true,
                      label: 'Touchpad for $name',
                      hint:
                          'Slide to move the pointer, tap to click, two fingers '
                          'to scroll, hold to right-click',
                      child: ColoredBox(
                        color: palette.sidebar,
                        child: AnimatedOpacity(
                          opacity: _touched ? 0 : 1,
                          duration: const Duration(milliseconds: 300),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'Slide to move · Tap to click\n'
                                'Two fingers to scroll · Hold to right-click',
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
                    'Search apps',
                    LucideIcons.search,
                    () => monitor.runCommand('launcher'),
                  ),
                  action(
                    'Next window',
                    LucideIcons.layers,
                    () => monitor.runCommand('cycle'),
                  ),
                  action(
                    _keyboard.hasFocus ? 'Hide keyboard' : 'Keyboard',
                    _keyboard.hasFocus
                        ? LucideIcons.keyboardOff
                        : LucideIcons.keyboard,
                    _toggleKeyboard,
                  ),
                  action(
                    'Notifications',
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
  }
}
