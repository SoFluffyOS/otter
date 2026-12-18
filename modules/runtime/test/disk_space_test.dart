import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/l10n/generated/runtime_localizations.dart';
import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/disk_space.dart';

void main() {
  test('df -Pk output gives the bytes available', () {
    // Android's toybox, inside Otter's sandbox on a Pixel 7.
    expect(
      parseDfAvailable(
        'Filesystem       1024-blocks     Used Available Capacity Mounted on\n'
        '/dev/block/dm-66   115249236 86218004  28900160      75% /data/user/0\n',
      ),
      28900160 * 1024,
    );
    // GNU df, with a device name long enough to wrap.
    expect(
      parseDfAvailable(
        'Filesystem 1024-blocks Used Available Capacity Mounted on\n'
        '/dev/mapper/a-very-long-volume-name\n'
        '  1000 400 600 40% /home\n',
      ),
      600 * 1024,
    );
    expect(parseDfAvailable(''), isNull);
    expect(parseDfAvailable('df: /nowhere: No such file\n'), isNull);
  });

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
