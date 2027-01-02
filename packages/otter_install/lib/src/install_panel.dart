import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// What an install is doing or needs, with how far it is and the buttons
/// that go on with it.
class InstallPanel extends StatelessWidget {
  const InstallPanel({
    super.key,
    required this.text,
    this.detail = '',
    this.progress = _none,
    this.actions = const [],
    this.error = false,
  });

  static const _none = -1.0;

  final String text;
  final String detail;

  /// From 0 to 1, null while unknown, or [_none] for no bar.
  final double? progress;
  final List<Widget> actions;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w400,
            color: error ? palette.error : null,
          ),
        ),
        if (progress != _none) ...[
          const SizedBox(height: 10),
          FluffyProgressBar(value: progress),
        ],
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            detail,
            maxLines: error ? 8 : 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: palette.secondaryText,
              fontFamily: error ? 'monospace' : null,
            ),
          ),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ],
    );
  }
}

/// Quiet text beside an install.
class InstallNote extends StatelessWidget {
  const InstallNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontWeight: FontWeight.w400,
      color: context.palette.secondaryText,
    ),
  );
}

/// A button of an [InstallPanel].
Widget installAction(
  String label,
  FutureOr<void> Function() onPressed, {
  bool primary = false,
  bool destructive = false,
  bool enabled = true,
}) => Button(
  variant: destructive
      ? ButtonVariant.destructive
      : primary
      ? ButtonVariant.primary
      : ButtonVariant.secondary,
  label: label,
  enable: enabled,
  onPressed: () => unawaited(Future.sync(onPressed)),
);
