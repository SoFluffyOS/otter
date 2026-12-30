import 'package:flutter_test/flutter_test.dart';
import 'package:otter_install/otter_install.dart';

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
}
