import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/services/debian/package_index.dart';

String _entry(
  String name, {
  String priority = 'optional',
  String? depends,
  String? preDepends,
  String? provides,
}) =>
    'Package: $name\n'
    'Version: 1.0\n'
    'Priority: $priority\n'
    '${depends == null ? '' : 'Depends: $depends\n'}'
    '${preDepends == null ? '' : 'Pre-Depends: $preDepends\n'}'
    '${provides == null ? '' : 'Provides: $provides\n'}'
    'Description: $name\n'
    ' long text\n'
    'Filename: pool/main/$name.deb\n'
    'Size: 10\n'
    'Installed-Size: 3\n'
    'SHA256: AA\n'
    '\n';

void main() {
  test('relations drop versions, architectures, profiles and qualifiers', () {
    expect(
      parseRelations(
        'libc6 (>= 2.36), python3:any | perl [amd64] <!nocheck>, , zlib1g',
      ),
      [
        ['libc6'],
        ['python3', 'perl'],
        ['zlib1g'],
      ],
    );
    expect(parseRelations(null), isEmpty);
  });

  test('the index keeps what it needs and skips broken entries', () {
    final index = PackageIndex.parse(
      '${_entry('dpkg', priority: 'required', preDepends: 'libc6')}'
      'Package: broken\nVersion: 1\n\n'
      '${_entry('libc6', priority: 'required')}',
    );
    expect(index.length, 2);
    final dpkg = index['dpkg']!;
    expect(dpkg.filename, 'pool/main/dpkg.deb');
    expect(dpkg.sha256, 'aa');
    expect(dpkg.installedKiB, 3);
    expect(dpkg.depends, [
      ['libc6'],
    ]);
    expect(index.minimalBase, ['dpkg', 'libc6', 'apt']);
  });

  test('resolving follows dependencies, alternatives and virtual names', () {
    final index = PackageIndex.parse(
      _entry('apt', depends: 'libapt, gpgv | sqv, awk') +
          _entry('libapt', preDepends: 'libc6') +
          _entry('libc6') +
          _entry('sqv', depends: 'libc6') +
          _entry('mawk', provides: 'awk (= 1.3)') +
          _entry('original-awk', provides: 'awk') +
          _entry('unrelated'),
    );
    final chosen = index.resolve(['apt']).map((p) => p.name);
    // gpgv doesn't exist, so sqv stands in; mawk is the first awk.
    expect(chosen, ['apt', 'libapt', 'sqv', 'mawk', 'libc6']);
  });

  test('a chosen alternative satisfies a later group', () {
    final index = PackageIndex.parse(
      _entry('a', depends: 'b, c | b') + _entry('b') + _entry('c'),
    );
    expect(index.resolve(['a']).map((p) => p.name), ['a', 'b']);
  });

  test('a missing need names every gap', () {
    final index = PackageIndex.parse(_entry('a', depends: 'x | y, z'));
    expect(
      () => index.resolve(['a']),
      throwsA(
        isA<MissingPackageException>().having((e) => e.names, 'names', [
          'x | y',
          'z',
        ]),
      ),
    );
  });
}
