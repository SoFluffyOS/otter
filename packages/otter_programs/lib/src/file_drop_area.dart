import 'dart:math' as math;

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';

/// Takes files dragged out of Files, where what runs in [child] can reach
/// them.
class FileDropArea extends StatefulWidget {
  const FileDropArea({
    super.key,
    required this.pathFor,
    required this.refusal,
    required this.onDrop,
    this.onOver,
    this.onLeave,
    this.outlined = false,
    this.enabled = true,
    required this.child,
  });

  /// What [child] calls a path of this device, or null when it can't reach
  /// it.
  final String? Function(String path) pathFor;

  /// What to say while files it can't reach are over it.
  final String Function(BuildContext context) refusal;

  /// Files were dropped at a point of the screen: [child]'s names for them.
  final void Function(List<String> paths, Offset at) onDrop;

  /// Files it could take are at a point of the screen.
  final void Function(List<String> paths, Offset at)? onOver;

  /// They went elsewhere, or were let go of elsewhere.
  final VoidCallback? onLeave;

  /// Whether an outline says the files can be dropped. What shows that
  /// itself needs none.
  final bool outlined;
  final bool enabled;
  final Widget child;

  @override
  State<FileDropArea> createState() => _FileDropAreaState();
}

class _FileDropAreaState extends State<FileDropArea> {
  /// The files over it, by [FileDropArea.child]'s names.
  List<String>? _over;

  /// Where files it can't reach are over it, from its top-left. They come
  /// from a window that may cover most of this one, but not that point.
  Offset? _refusedAt;

  Offset _inside(Offset at) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(at);

  bool _enter(DragTargetDetails<DraggedFiles> details) {
    final here = details.data.paths;
    if (!widget.enabled || here == null || here.isEmpty) return false;
    final paths = [for (final path in here) ?widget.pathFor(path)];
    final all = paths.length == here.length;
    setState(() {
      _over = all ? paths : null;
      _refusedAt = all ? null : _inside(details.offset);
    });
    return all;
  }

  void _leave() {
    final over = _over != null;
    setState(() {
      _over = null;
      _refusedAt = null;
    });
    if (over) widget.onLeave?.call();
  }

  void _drop(DragTargetDetails<DraggedFiles> details) {
    final paths = _over;
    setState(() => _over = null);
    if (paths != null) widget.onDrop(paths, details.offset);
  }

  @override
  void dispose() {
    // The drag goes on without it, and tells it nothing more.
    if (_over != null) widget.onLeave?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DragTarget<DraggedFiles>(
    onWillAcceptWithDetails: _enter,
    onMove: (details) {
      if (_over case final paths?) widget.onOver?.call(paths, details.offset);
      if (_refusedAt != null) {
        setState(() => _refusedAt = _inside(details.offset));
      }
    },
    onLeave: (_) => _leave(),
    onAcceptWithDetails: _drop,
    builder: (context, _, _) => Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (widget.outlined && _over != null)
          const Positioned.fill(child: IgnorePointer(child: _Outline())),
        if (_refusedAt case final at?)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomSingleChildLayout(
                delegate: _ByPointer(at),
                child: _Refusal(widget.refusal(context)),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Outline extends StatelessWidget {
  const _Outline();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: roundedDecoration(
      BorderRadius.circular(DesktopLook.of(context).islandRadius),
      side: BorderSide(color: context.palette.primary, width: 2),
    ),
  );
}

/// Puts a note under the pointer and the name of what it drags, or over it
/// where there's no room below.
class _ByPointer extends SingleChildLayoutDelegate {
  const _ByPointer(this.at);

  final Offset at;

  static const _below = 48.0, _above = 12.0, _margin = 8.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(
          0,
          math.min(constraints.maxWidth - 2 * _margin, 320),
        ),
        maxHeight: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final right = math.max(_margin, size.width - childSize.width - _margin);
    final below = at.dy + _below;
    return Offset(
      (at.dx - childSize.width / 2).clamp(_margin, right),
      below + childSize.height + _margin <= size.height
          ? below
          : math.max(_margin, at.dy - _above - childSize.height),
    );
  }

  @override
  bool shouldRelayout(_ByPointer oldDelegate) => oldDelegate.at != at;
}

class _Refusal extends StatelessWidget {
  const _Refusal(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: roundedDecoration(
        BorderRadius.circular(10),
        color: palette.raised,
        shadows: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: palette.onSurface),
        ),
      ),
    );
  }
}
