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
  await Isolate.spawn(_hash, (path, port.sendPort), onError: port.sendPort);

  // The worker stops by itself, so the file is closed by the time this
  // returns: Windows won't delete a file that is still open.
  SendPort? worker;
  void stop() => worker?.send(null);

  cancel?.addHook(stop);
  try {
    await for (final message in port) {
      switch (message) {
        case final SendPort line:
          worker = line;
          if (cancel?.isCancelled ?? false) stop();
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

/// Sends where to stop it, the bytes read so far, and then the sum, or null
/// when it was stopped.
Future<void> _hash((String, SendPort) work) async {
  final (path, port) = work;
  final line = ReceivePort();
  var stopped = false;
  line.listen((_) => stopped = true);
  port.send(line.sendPort);
  final file = await File(path).open();
  final out = _Sum();
  final hash = sha256.startChunkedConversion(out);
  const part = 1 << 20;
  var done = 0, told = 0;
  try {
    while (!stopped) {
      final bytes = file.readSync(part);
      if (bytes.isEmpty) break;
      hash.add(bytes);
      done += bytes.length;
      if (done - told >= 16 * part) port.send(told = done);
      // Lets a stop come in.
      await Future<void>.delayed(Duration.zero);
    }
  } finally {
    file.closeSync();
    line.close();
  }
  hash.close();
  port.send(stopped ? null : '${out.value}');
}

class _Sum implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
