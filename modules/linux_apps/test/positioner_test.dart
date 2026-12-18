import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/services/positioner.dart';

void main() {
  const bounds = (x: 0, y: 0, width: 200, height: 100);

  PopupRules menu() => PopupRules()
    ..width = 50
    ..height = 30
    ..anchorRect = (x: 10, y: 10, width: 20, height: 20)
    ..anchor =
        6 // bottom left
    ..gravity = 8; // bottom right

  test('a menu opens below its button, from its left edge', () {
    expect(placePopup(menu(), bounds), (x: 10, y: 30, width: 50, height: 30));
  });

  test('the offset moves it', () {
    final rules = menu()
      ..offsetX = 2
      ..offsetY = -4;
    expect(placePopup(rules, bounds), (x: 12, y: 26, width: 50, height: 30));
  });

  test('near the right edge it slides back in', () {
    final rules = menu()
      ..anchorRect = (x: 180, y: 10, width: 10, height: 10)
      ..adjustment = 1; // slide x
    expect(placePopup(rules, bounds).x, 150);
  });

  test('near the bottom it flips above its button', () {
    final rules = menu()
      ..anchorRect = (x: 10, y: 80, width: 20, height: 10)
      ..adjustment = 8; // flip y
    expect(placePopup(rules, bounds), (x: 10, y: 50, width: 50, height: 30));
  });

  test('when nothing else fits it shrinks', () {
    final rules = menu()
      ..height = 300
      ..anchorRect = (x: 10, y: 0, width: 20, height: 1)
      ..anchor =
          1 // top
      ..adjustment = 32; // resize y
    expect(placePopup(rules, bounds).height, lessThanOrEqualTo(100));
  });

  test('without adjustments it stays where it asked', () {
    final rules = menu()..anchorRect = (x: 180, y: 10, width: 10, height: 10);
    expect(placePopup(rules, bounds).x, 180);
  });
}
