import 'dart:math' as math;

/// Turns a finger's travel into the pointer's: slow moves stay precise and
/// quick ones cross the monitor, as on a laptop touchpad.
class PointerAcceleration {
  const PointerAcceleration({this.speed = 1});

  /// The person's speed setting; 1 is normal.
  final double speed;

  /// Under this finger speed, in logical pixels a millisecond, the pointer
  /// follows one to one.
  static const precise = .25;

  /// The most a quick move is multiplied.
  static const most = 3.5;

  /// The pointer's travel for a finger's [dx], [dy] over [elapsed].
  (double, double) apply(double dx, double dy, Duration elapsed) {
    final ms = math.max(elapsed.inMicroseconds / 1000, 1.0);
    final velocity = math.sqrt(dx * dx + dy * dy) / ms;
    final gain = math.min(1 + math.max(velocity - precise, 0) * 2, most);
    return (dx * gain * speed, dy * gain * speed);
  }
}
