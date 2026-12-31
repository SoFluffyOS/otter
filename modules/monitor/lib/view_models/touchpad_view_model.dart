import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/services.dart';

/// What the phone's touchpad and keyboard send to the monitor.
class TouchpadViewModel implements TouchpadSink {
  TouchpadViewModel(this._link, MonitorSettings settings)
    : _settings = settings {
    gestures = TouchpadGestures(this, tapToClick: settings.tapToClick);
  }

  final MonitorLink _link;
  MonitorSettings _settings;
  late final TouchpadGestures gestures;

  /// The keys of a keyboard plugged into the phone.
  late final plugged = PluggedKeys(_link.send);

  set settings(MonitorSettings value) {
    _settings = value;
    gestures.tapToClick = value.tapToClick;
  }

  @override
  void move(double dx, double dy, Duration elapsed) {
    final (x, y) = PointerAcceleration(speed: _settings.speed)
        .apply(dx, dy, elapsed);
    _link.send(PointerMoved(x, y));
  }

  @override
  void scroll(double dx, double dy) {
    // A wheel's delta moves the view; natural scrolling moves the content
    // with the fingers instead.
    final sign = _settings.naturalScroll ? -1 : 1;
    _link.send(PointerScrolled(dx * sign * 1.5, dy * sign * 1.5));
  }

  @override
  void click(PointerButton button) => _link.send(ButtonClicked(button));

  @override
  void press(PointerButton button) => _link.send(ButtonPressed(button));

  @override
  void release(PointerButton button) => _link.send(ButtonReleased(button));

  /// The phone's keyboard field changed from [before] to [after].
  void typed(String before, String after) {
    final edit = editBetween(before, after);
    if (edit.deleted == 0 && edit.inserted.isEmpty) return;
    _link.send(TextTyped(deleted: edit.deleted, inserted: edit.inserted));
  }

  void key(MonitorKey key) => _link.send(KeyPressed(key));

  void dispose() {
    plugged.release();
    gestures.dispose();
  }
}
