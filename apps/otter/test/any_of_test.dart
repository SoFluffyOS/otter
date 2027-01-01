import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';

void main() {
  test('one of them is enough, and it tells when that changes', () {
    final windows = ValueNotifier(false), phone = ValueNotifier(false);
    final either = AnyOf([windows, phone]);
    final told = <bool>[];
    either.addListener(() => told.add(either.value));
    phone.value = true;
    windows.value = true;
    phone.value = false;
    windows.value = false;
    expect(told, [true, false]);
    either.dispose();
    windows
      ..value = true
      ..dispose();
    phone.dispose();
  });
}
