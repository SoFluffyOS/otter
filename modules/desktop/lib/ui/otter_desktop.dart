import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_desktop/ui/widgets/widgets.dart';
import 'package:otter_desktop/view_models/view_models.dart';

/// The local single-screen desktop. The application owns [model].
class OtterDesktop extends StatelessWidget {
  const OtterDesktop({
    super.key,
    required this.model,
    this.wallpaperStore,
    this.monitorWallpaperStore,
    this.chooseWallpaper,
    this.moreIcons,
    this.media,
    this.sound,
    this.onScreenshot,
    this.clipboard,
  });

  final DesktopViewModel model;

  /// Keeps a picture wallpaper. Null offers only the built-in wallpapers.
  final WallpaperStore? wallpaperStore;

  /// Keeps the picture of a monitor with a wallpaper of its own.
  final WallpaperStore? monitorWallpaperStore;

  /// The system's picture picker, offered in Settings.
  final Future<Uint8List?> Function()? chooseWallpaper;

  /// Icons for the apps of [DesktopViewModel.moreApps], [size] across, or
  /// null for the generic one.
  final Widget? Function(AppId id, double size)? moreIcons;

  /// What plays, shown over the notifications and by a widget on the desktop.
  /// Null leaves both out.
  final MediaProvider? media;

  /// The device's volume, in the notification panel. Null leaves it out.
  final SoundOutput? sound;

  /// Takes a picture of the desktop, and disposes it. Null leaves the button
  /// and the shortcut for one out.
  final ValueChanged<ui.Image>? onScreenshot;

  /// What was copied last, to paste it again. Null leaves it out.
  final ClipboardHistory? clipboard;

  Widget _icon(AppId id, double size) {
    if (moreIcons?.call(id, size) case final icon?) return icon;
    final (glyph, color) = switch (id) {
      DesktopViewModel.notes => (
        LucideIcons.notebookPen,
        const Color(0xff108a80),
      ),
      DesktopViewModel.files => (LucideIcons.folder, const Color(0xffe49325)),
      DesktopViewModel.settings => (
        LucideIcons.settings,
        const Color(0xff59657d),
      ),
      DesktopViewModel.terminal => (
        LucideIcons.squareTerminal,
        const Color(0xff2b2f3a),
      ),
      _ => (LucideIcons.layoutGrid, model.preferences.style.accent),
    };

    return AppTile(glyph, color, size: size);
  }

  @override
  Widget build(BuildContext context) => FluffyDesktop(
    controller: model.controller,
    preferences: model.preferences,
    onReady: (_) => model.start(),
    settingsId: DesktopViewModel.settings,
    iconBuilder: _icon,
    systemTrayBuilder: (_) => OtterTray(model: model),
    notifications: model.notifications,
    media: media,
    sound: sound,
    onScreenshot: onScreenshot,
    clipboard: clipboard,
    system: model.status,
    minimizeOnBack: true,
    wallpaperStore: wallpaperStore,
    secondWallpaperStore: monitorWallpaperStore,
    chooseWallpaper: chooseWallpaper,
  );
}
