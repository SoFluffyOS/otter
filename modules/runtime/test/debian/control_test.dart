import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/services/debian/control.dart';

void main() {
  test('paragraphs keep continuation lines and survive CRLF', () {
    final paragraphs = parseControl(
      'Package: one\r\nDescription: short\r\n more\r\n\tand more\r\n\r\n\n'
      'Package: two\nNot a field line\nSize: 4\n',
    );
    expect(paragraphs, hasLength(2));
    expect(paragraphs[0]['Description'], 'short\nmore\nand more');
    expect(paragraphs[1], {'Package': 'two', 'Size': '4'});
  });

  test('the signed text of InRelease loses its armor', () {
    const signed =
        '-----BEGIN PGP SIGNED MESSAGE-----\n'
        'Hash: SHA512\n'
        '\n'
        'Origin: Debian\n'
        '- -dash escaped\n'
        '-----BEGIN PGP SIGNATURE-----\n'
        'abc\n'
        '-----END PGP SIGNATURE-----\n';
    expect(clearsignedText(signed), 'Origin: Debian\n-dash escaped');
    expect(clearsignedText('Origin: Debian'), 'Origin: Debian');
  });

  test('release hashes come from the SHA256 list only', () {
    final hashes = releaseHashes(
      'Origin: Debian\n'
      'MD5Sum:\n'
      ' 0123 10 main/binary-arm64/Packages.gz\n'
      'SHA256:\n'
      ' ABCDEF 1234 main/binary-arm64/Packages.gz\n'
      ' 99 notanumber main/binary-arm64/Packages\n'
      ' feed 42 main/binary-arm64/Packages.xz\n',
    );
    expect(hashes.keys, [
      'main/binary-arm64/Packages.gz',
      'main/binary-arm64/Packages.xz',
    ]);
    expect(hashes['main/binary-arm64/Packages.gz'], (
      sha256: 'abcdef',
      size: 1234,
    ));
  });
}
