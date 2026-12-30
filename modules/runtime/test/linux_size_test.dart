import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/l10n/generated/runtime_localizations.dart';
import 'package:otter_runtime/l10n/l10n.dart';

void main() {
  test('sizes read in megabytes with the language\'s decimal mark', () {
    final en = lookupRuntimeLocalizations(const Locale('en'));
    final vi = lookupRuntimeLocalizations(const Locale('vi'));
    expect(linuxSize(en, 1500000), '1.5 MB');
    expect(linuxSize(vi, 1500000), '1,5 MB');
    expect(linuxSize(en, 290400000), '290 MB');
    expect(
      vi.linuxProblemSpace(linuxSize(vi, 290400000), linuxSize(vi, 1500000)),
      'Không đủ dung lượng trống. Debian cần khoảng 290 MB, '
      'nhưng chỉ còn trống 1,5 MB.',
    );
  });
}
