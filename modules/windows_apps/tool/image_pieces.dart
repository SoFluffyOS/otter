import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:otter_windows_apps/services/windows_image.dart';

/// Writes the hashes of the pieces of Microsoft's image, which Otter ships so
/// it can check each piece by itself. Run it in modules/windows_apps:
///
///     dart run tool/image_pieces.dart windows.esd
///
/// The image has to match the hash that Microsoft tells.
Future<void> main(List<String> arguments) async {
  const image = WindowsImage.english;
  final file = await File(arguments.single).open();
  final whole = _Sum();
  final all = sha256.startChunkedConversion(whole);
  final sums = BytesBuilder();
  for (;;) {
    final piece = await file.read(WindowsImage.pieceSize);
    if (piece.isEmpty) break;
    all.add(piece);
    sums.add(sha256.convert(piece).bytes);
  }
  await file.close();
  all.close();
  if ('${whole.value}' != image.sha256) {
    stderr.writeln('This is another image: ${whole.value}');
    exitCode = 1;
    return;
  }
  final to = image.pieces.replaceFirst('packages/otter_windows_apps/', '');
  await File(to).writeAsBytes(sums.takeBytes());
  stdout.writeln('$to is written.');
}

class _Sum implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
