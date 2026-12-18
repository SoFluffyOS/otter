import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/services/debian/debian_keys.dart';
import 'package:otter_runtime/services/debian/openpgp.dart';

import 'test_signer.dart';

/// Signed by gpg 2.4 with the test key: a dash-escaped line, and a line
/// with trailing spaces, which signing leaves out.
const _byGpg =
    '-----BEGIN PGP SIGNED MESSAGE-----\n'
    'Hash: SHA256\n'
    '\n'
    'Origin: Test\n'
    'Suite: trixie\n'
    'Note: trailing spaces   \n'
    '- - a line that starts with a dash\n'
    'SHA256:\n'
    ' abc 1 main/x\n'
    '-----BEGIN PGP SIGNATURE-----\n'
    '\n'
    'iQEzBAEBCAAdFiEEBz/wj/pxQ2U/5cMpPINFzvz90C4FAmslAPQACgkQPINFzvz9\n'
    '0C7BDggAs/wNjjkLWWg6juuoWbiEfmOjqrlEP3+4iEs0QooExyOvbisRhUtpJsD2\n'
    'GyTfee/Hqtks7TPyo8Imhoyj+TWZQBleq8TutZvCQuKsPlONs/Ss8JiuG6Vx2hyu\n'
    'WJHnTxW2/XDu2De1cGs1fmPA5Sp9pi5+6/UEUjG48fNjwhDZfEv9vF0AZUl8wrSf\n'
    'lNrnnF2Y3t2aF/O4ds0npXt6xAZAgkAcYW8tjeEPdiYxqQiV3kIUrEcHIKSJ3oEc\n'
    'G+X9eSg7UbVyjhN1zLtT4q7jVG8Xl5O+ieFB6G1KYOkvCAyTQmitKaxqXsWGgPjQ\n'
    'b/6t5OaAq0syUWUTmdVMPRwKnOzSww==\n'
    '=kSyL\n'
    '-----END PGP SIGNATURE-----\n';

String _hex(List<int> bytes) => bytes
    .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
    .join()
    .toUpperCase();

void main() {
  test('a document gpg signed checks out against its key', () {
    expect(
      _hex(testKeys.single.fingerprint),
      '073FF08FFA7143653FE5C3293C8345CEFCFDD02E',
    );
    expect(verifyClearsigned(_byGpg, testKeys), isTrue);
    // Trailing spaces aren't signed, and lines may end in CR LF.
    expect(
      verifyClearsigned(_byGpg.replaceFirst('spaces   ', 'spaces'), testKeys),
      isTrue,
    );
    expect(
      verifyClearsigned(_byGpg.replaceAll('\n', '\r\n'), testKeys),
      isTrue,
    );
  });

  test('a changed word, an unknown key or no signature fails', () {
    expect(
      verifyClearsigned(_byGpg.replaceFirst('trixie', 'trixiE'), testKeys),
      isFalse,
    );
    expect(
      verifyClearsigned(_byGpg.replaceFirst('abc 1', 'abd 1'), testKeys),
      isFalse,
    );
    expect(verifyClearsigned(_byGpg, debianArchiveKeys), isFalse);
    expect(verifyClearsigned('Suite: trixie\n', testKeys), isFalse);
    expect(
      verifyClearsigned(
        _byGpg.replaceFirst(RegExp(r'iQEz[A-Za-z0-9+/]+'), 'iQEz'),
        testKeys,
      ),
      isFalse,
    );
  });

  test('documents the tests sign check out the same way', () {
    const text = 'Suite: trixie\n- dash\nSHA256:\n abc 1 main/x';
    final document = clearsign(text);
    expect(verifyClearsigned(document, testKeys), isTrue);
    expect(
      verifyClearsigned(document.replaceFirst('dash', 'dish'), testKeys),
      isFalse,
    );
  });

  test('Debian\'s archive key and its signing subkey are carried', () {
    final fingerprints = debianArchiveKeys.map((key) => _hex(key.fingerprint));
    expect(fingerprints, contains(debianArchiveKeyFingerprint));
    // The subkey that signs trixie's InRelease since 2025.
    expect(fingerprints, contains('B8E5F13176D2A7A75220028078DBA3BC47EF2265'));
    expect(
      debianArchiveKeys.every((key) => key.modulus.bitLength == 4096),
      isTrue,
    );
  });
}
