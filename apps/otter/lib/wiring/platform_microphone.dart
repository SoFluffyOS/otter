import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_runtime/otter_runtime.dart';

/// Android's microphone for Debian: its permission, and what it hears while
/// a program records.
class PlatformMicrophone implements MicrophoneAccess, SoundInput {
  PlatformMicrophone() {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'listening') return;
      final said = call.arguments as Map<Object?, Object?>;
      final on = said['on'] == true;
      listening.value = on;
      // Allowed only once, and Android has since taken it back.
      if (on && said['allowed'] != true && _inFront) onRefused?.call();
    });
  }

  static const _channel = MethodChannel('dev.sofluffy.otter/microphone');
  static const _permissions = MethodChannel('dev.sofluffy.otter/permissions');

  static PlatformMicrophone? forPlatform() =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? PlatformMicrophone()
      : null;

  /// Whether a program records now.
  final listening = ValueNotifier(false);

  /// A program records, and Android doesn't let Otter.
  VoidCallback? onRefused;

  /// Android shows its question only over the app in front.
  static bool get _inFront => switch (WidgetsBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
    _ => false,
  };

  @override
  Future<bool> ask() async =>
      await _permissions.invokeMethod<bool>('microphone') ?? false;

  @override
  Future<void> openSettings() =>
      _permissions.invokeMethod<void>('openSettings');

  @override
  Future<void> open(String path) => _channel.invokeMethod<void>('open', {
    'path': path,
    'rate': SoundHost.rate,
    'title': runtimeL10n().linuxMicrophoneTitle,
    'channel': runtimeL10n().linuxMicrophone,
  });

  @override
  Future<void> close() async {
    listening.value = false;
    await _channel.invokeMethod<void>('close');
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
    listening.dispose();
  }
}

/// Says among the desktop's notifications that a program records, for as
/// long as it does.
class MicrophoneNotice {
  MicrophoneNotice(this.listening, this.desktop) {
    listening.addListener(_changed);
    _changed();
  }

  static const id = NotificationId('microphone');

  final ValueListenable<bool> listening;
  final DesktopViewModel desktop;

  void _changed() {
    if (!listening.value) return desktop.notifications.remove(id);
    final l10n = runtimeL10n();
    desktop.tell(
      id,
      title: l10n.linuxMicrophoneTitle,
      body: l10n.linuxMicrophoneNotice,
      page: linuxPageId,
    );
  }

  void dispose() => listening.removeListener(_changed);
}
