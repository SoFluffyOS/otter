import 'package:flutter/foundation.dart';

/// Whether any of several things is so.
class AnyOf extends ValueNotifier<bool> {
  AnyOf(this._all) : super(_all.any((one) => one.value)) {
    for (final one in _all) {
      one.addListener(_check);
    }
  }

  final List<ValueListenable<bool>> _all;

  void _check() => value = _all.any((one) => one.value);

  @override
  void dispose() {
    for (final one in _all) {
      one.removeListener(_check);
    }
    super.dispose();
  }
}
