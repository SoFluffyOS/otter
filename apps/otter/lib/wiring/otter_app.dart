import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:otter_desktop/otter_desktop.dart';

/// Owns one desktop and its persistence adapter for the lifetime of the app.
class OtterApp extends StatefulWidget {
  const OtterApp({super.key, required this.storage});

  final DesktopStorage storage;

  @override
  State<OtterApp> createState() => _OtterAppState();
}

class _OtterAppState extends State<OtterApp> {
  late final _model = DesktopViewModel(widget.storage);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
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
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Otter',
    theme: const DesktopStyle().theme,
    home: ListenableBuilder(
      listenable: _model.preferences,
      child: SafeArea(child: OtterDesktop(model: _model)),
      builder: (context, desktop) {
        final (background, bars) = switch (_model.preferences.dark) {
          true => (const Color(0xff090e28), SystemUiOverlayStyle.light),
          false => (const Color(0xfff2f2f7), SystemUiOverlayStyle.dark),
        };

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: bars,
          child: Scaffold(backgroundColor: background, body: desktop),
        );
      },
    ),
  );
}
