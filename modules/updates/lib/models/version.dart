/// A version such as `v0.2.0`, `0.2.0+3` or `0.3.0-beta.1`, in the order of
/// semantic versioning: number by number, and a test version (`-beta.1`)
/// before the release it leads to.
final class OtterVersion implements Comparable<OtterVersion> {
  const OtterVersion._(this._numbers, this._test);

  /// Reads [text], with or without a leading `v`. The build number after a
  /// `+` doesn't count. Null when it isn't a version.
  static OtterVersion? tryParse(String text) {
    final match = RegExp(
      r'^v?(\d{1,9})\.(\d{1,9})\.(\d{1,9})(?:-([0-9A-Za-z.-]+))?(?:\+.*)?$',
    ).firstMatch(text.trim());
    if (match == null) return null;
    return OtterVersion._([
      for (var i = 1; i <= 3; i++) int.parse(match.group(i)!),
    ], match.group(4)?.split('.') ?? const []);
  }

  final List<int> _numbers;

  /// What follows a `-`, split at the dots. Empty for a release.
  final List<String> _test;

  bool operator >(OtterVersion other) => compareTo(other) > 0;

  @override
  int compareTo(OtterVersion other) {
    for (final (i, number) in _numbers.indexed) {
      final order = number.compareTo(other._numbers[i]);
      if (order != 0) return order;
    }
    if (_test.isEmpty || other._test.isEmpty) {
      return (_test.isEmpty ? 1 : 0) - (other._test.isEmpty ? 1 : 0);
    }
    for (var i = 0; i < _test.length && i < other._test.length; i++) {
      final order = _part(_test[i], other._test[i]);
      if (order != 0) return order;
    }
    return _test.length.compareTo(other._test.length);
  }

  /// Numbers go by their value, and before words.
  static int _part(String a, String b) =>
      switch ((int.tryParse(a), int.tryParse(b))) {
        (final x?, final y?) => x.compareTo(y),
        (_?, null) => -1,
        (null, _?) => 1,
        (null, null) => a.compareTo(b),
      };

  @override
  bool operator ==(Object other) =>
      other is OtterVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(_numbers),
    // `01` and `1` are the same number.
    Object.hashAll([for (final part in _test) int.tryParse(part) ?? part]),
  );

  @override
  String toString() => [_numbers.join('.'), ?_tag].join('-');

  String? get _tag => _test.isEmpty ? null : _test.join('.');
}
