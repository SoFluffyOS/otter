import 'dart:ui' as ui;

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_windows_apps/services/host_messages.dart';
import 'package:otter_windows_apps/services/windows_apps.dart';

/// The icon of one of [apps]' programs, which Windows gives while it runs.
class WindowsAppIcon extends StatelessWidget {
  const WindowsAppIcon(this.apps, this.app, {super.key, required this.size});

  final WindowsApps apps;
  final AppId app;
  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([apps.session, apps.session.programs]),
    builder: (context, _) => WindowsProgramIcon(apps.iconOf(app), size: size),
  );
}

/// A Windows program's icon as an app icon, on a tile shaped like Otter's
/// own, [size] across. Without one, a tile that stands for any window.
class WindowsProgramIcon extends StatefulWidget {
  const WindowsProgramIcon(this.icon, {super.key, required this.size});

  final WindowsIcon? icon;
  final double size;

  @override
  State<WindowsProgramIcon> createState() => _WindowsProgramIconState();
}

class _WindowsProgramIconState extends State<WindowsProgramIcon> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(WindowsProgramIcon old) {
    super.didUpdateWidget(old);
    if (old.icon != widget.icon) _decode();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  void _decode() {
    final icon = widget.icon;
    if (icon == null) {
      _image?.dispose();
      _image = null;
      return;
    }
    ui.decodeImageFromPixels(
      icon.pixels,
      icon.size,
      icon.size,
      ui.PixelFormat.bgra8888,
      (image) {
        if (!mounted || widget.icon != icon) {
          image.dispose();
          return;
        }
        setState(() {
          _image?.dispose();
          _image = image;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    if (widget.icon == null) {
      return AppTile(
        LucideIcons.appWindow,
        const Color(0xff2f6fd0),
        size: size,
      );
    }
    final picture = size * .78;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: roundedDecoration(
          BorderRadius.circular(size * .27),
          color: context.palette.raised,
        ),
        child: RawImage(
          image: _image,
          width: picture,
          height: picture,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
