import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter/wiring/platform_files.dart';

/// Owns one desktop and its persistence adapter for the lifetime of the app.
class OtterApp extends StatefulWidget {
  const OtterApp({super.key, required this.storage, this.battery, this.files});

  final DesktopStorage storage;
  final BatteryBackend? battery;

  /// The device storage Files shows. Null shows the bundled samples.
  final PlatformFiles? files;

  @override
  State<OtterApp> createState() => _OtterAppState();
}

class _OtterAppState extends State<OtterApp> {
  late final _model = DesktopViewModel(
    widget.storage,
    battery: widget.battery,
    sources: widget.files?.sources,
    openFile: widget.files?.open,
  );
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    widget.files?.attach(_model.fileWorkspace);
    _lifecycle = AppLifecycleListener(
      // Access may have been allowed in system settings meanwhile.
      onResume: () => unawaited(widget.files?.recheck()),
      onInactive: _flush,
      onPause: _flush,
      onDetach: _flush,
    );
  }

  void _flush() => unawaited(_model.storage.flush());

  @override
  void dispose() {
    _lifecycle.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model.preferences,
    child: OtterDesktop(model: _model),
    builder: (context, desktop) {
      final (background, bars) = switch (_model.preferences.dark) {
        true => (const Color(0xff090e28), SystemUiOverlayStyle.light),
        false => (const Color(0xfff2f2f7), SystemUiOverlayStyle.dark),
      };
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: bars,
        child: DesktopApp(
          title: 'Otter',
          style: _model.preferences.style,
          background: background,
          home: desktop!,
        ),
      );
    },
  );
}
