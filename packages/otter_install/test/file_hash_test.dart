import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_install/otter_install.dart';

void main() {
  late File file;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('otter_hash');
    addTearDown(() => folder.deleteSync(recursive: true));
    file = File('${folder.path}/file')
      ..writeAsBytesSync(List.filled(40 << 20, 7));
  });

  test('sums a file up in parts, telling how far it is', () async {
    final told = <int>[];
    final sum = await fileSha256(file.path, progress: told.add);
    expect(sum, '${sha256.convert(file.readAsBytesSync())}');
    expect(told, [16 << 20, 32 << 20]);
  });

  test('stops when asked, and tells of a file that isn\'t there', () async {
    final cancel = InstallCancel();
    await expectLater(
      fileSha256(file.path, cancel: cancel, progress: (_) => cancel.cancel()),
      throwsA(isA<InstallCancelled>()),
    );
    // Windows only deletes a file nobody has open.
    file.deleteSync();
    await expectLater(
      fileSha256('${file.path}.gone'),
      throwsA(isA<FileSystemException>()),
    );
  });
}
