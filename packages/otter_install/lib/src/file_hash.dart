import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:otter_install/src/cancel.dart';

/// The SHA-256 of the file at [path], in lower-case digits, worked out
/// beside the interface. [progress] gets the bytes read so far.
Future<String> fileSha256(
  String path, {
  void Function(int bytes)? progress,
  InstallCancel? cancel,
}) async {
  cancel?.check();
  final port = ReceivePort();
  final worker = await Isolate.spawn(_hash, (
    path,
    port.sendPort,
  ), onError: port.sendPort);
  void stop() {
    worker.kill(priority: Isolate.immediate);
    port.sendPort.send(null);
  }

  cancel?.addHook(stop);
  if (cancel?.isCancelled ?? false) stop();
  try {
    await for (final message in port) {
      switch (message) {
        case final int bytes:
          progress?.call(bytes);
        case final String sum:
          return sum;
        case [final Object error, _]:
          throw FileSystemException('$error', path);
        case null:
          throw const InstallCancelled();
      }
    }
    throw const InstallCancelled();
  } finally {
    cancel?.removeHook(stop);
    port.close();
  }
}

Future<void> _hash((String, SendPort) work) async {
  final (path, port) = work;
  final file = await File(path).open();
  final out = _Sum();
  final hash = sha256.startChunkedConversion(out);
  const part = 1 << 20;
  var done = 0, told = 0;
  while (true) {
    final bytes = file.readSync(part);
    if (bytes.isEmpty) break;
    hash.add(bytes);
    done += bytes.length;
    if (done - told >= 16 * part) port.send(told = done);
  }
  hash.close();
  file.closeSync();
  port.send('${out.value}');
}

class _Sum implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
