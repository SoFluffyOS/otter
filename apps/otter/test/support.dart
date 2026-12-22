import 'package:flutter_test/flutter_test.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// Like find.byTooltip, for the kit's tooltips.
/// A control's tooltip may add its keys after its name, as in "Launcher
/// (Ctrl+Shift+L)": [message] finds it either way.
Finder findTooltip(String message) => find.byWidgetPredicate(
  (widget) =>
      widget is FluffyTooltip &&
      (widget.message == message || widget.message.startsWith('$message (')),
  description: 'FluffyTooltip "$message"',
);
