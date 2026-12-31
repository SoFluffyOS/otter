import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:otter_install/otter_install.dart';
import 'package:otter_windows_apps/services/windows_folders.dart';
import 'package:otter_windows_apps/services/windows_image.dart';
import 'package:otter_windows_apps/services/windows_pieces.dart';

/// Which Windows is installed, and since when.
typedef WindowsInfo = ({String build, DateTime installedAt});

/// What an install does, in order: it looks at what an earlier one left,
/// downloads and unpacks at the same time, and unpacks the rest.
enum WindowsStep { check, download, unpack }

/// How far a step is, in bytes. [total] is null while unknown.
typedef WindowsProgress = ({WindowsStep step, int done, int? total});

/// What kept Windows from being installed or removed.
enum WindowsProblem {
  unreachable,
  timeout,
  serverError,

  /// Too little free space.
  space,

  /// The image isn't the one Microsoft made.
  checksum,
  unpack,
  remove,

  /// Microsoft's installer for the Visual C++ runtime failed.
  runtime,
  unexpected,
}

/// An install that didn't work out.
class WindowsInstallFailed implements Exception {
  const WindowsInstallFailed(
    this.problem, {
    this.details = '',
    this.needed = 0,
    this.free = 0,
  });

  WindowsInstallFailed.network(NetworkFailed failure)
    : this(switch (failure.problem) {
        NetworkProblem.unreachable => WindowsProblem.unreachable,
        NetworkProblem.timeout => WindowsProblem.timeout,
        NetworkProblem.serverError => WindowsProblem.serverError,
      }, details: failure.details);

  final WindowsProblem problem;

  /// The system's or the unpacker's own words.
  final String details;

  /// For [WindowsProblem.space], in bytes.
  final int needed, free;

  @override
  String toString() => details.isEmpty ? problem.name : details;
}

/// Installs and removes Windows.
abstract interface class WindowsInstaller {
  WindowsImage get image;

  /// What is installed, or null.
  Future<WindowsInfo?> installed();

  /// How much an install that was stopped had downloaded, in bytes.
  Future<int> downloaded();

  /// Downloads the pieces of the image that Windows needs, checks each and
  /// unpacks them. Cancelled, it keeps what it has for the next time.
  Future<WindowsInfo> install({
    required InstallCancel cancel,
    required void Function(WindowsProgress progress) onProgress,
  });

  /// Deletes what was downloaded.
  Future<void> discard();

  /// Deletes Windows and everything in it.
  Future<void> remove();
}

/// Installs Windows from Microsoft's server with the engine's unpacker.
class WindowsDownloadInstaller implements WindowsInstaller {
  WindowsDownloadInstaller(
    this.folders, {
    required this.unpacker,
    required this.sums,
    this.image = WindowsImage.english,
    this.pieceSize = WindowsImage.pieceSize,
    this.space = freeBytes,
    this.pause = const Duration(seconds: 3),
  });

  final WindowsFolders folders;

  /// The engine's program that reads the image.
  final String unpacker;

  /// Reads the hashes at [WindowsImage.pieces].
  final Future<Uint8List> Function(String asset) sums;
  final int pieceSize;

  @override
  final WindowsImage image;

  /// Tells how many bytes are free at a path.
  final Future<int?> Function(String path) space;

  /// How long to wait before trying a broken connection again.
  final Duration pause;

  @override
  Future<WindowsInfo?> installed() async {
    // It only gets its place once it's whole.
    final proof = File(folders.proof);
    if (!await proof.exists()) return null;
    // An install that ended right after may have left the image.
    await discard();
    try {
      if (jsonDecode(await File(folders.about).readAsString()) case {
        'build': final String build,
        'installedAt': final String at,
      }) {
        return (build: build, installedAt: DateTime.parse(at));
      }
    } on Exception {
      // It's there all the same.
    }
    return (build: image.build, installedAt: (await proof.stat()).changed);
  }

  @override
  Future<int> downloaded() async {
    final old = File(folders.oldImage);
    if (await old.exists()) await old.delete();
    return WindowsPieces.doneIn(folders.pieces);
  }

  @override
  Future<WindowsInfo> install({
    required InstallCancel cancel,
    required void Function(WindowsProgress progress) onProgress,
  }) async {
    await removeTree(folders.removing);
    await _checkSpace();
    final hashes = await sums(image.pieces);
    cancel.check();
    void step(WindowsStep step, int done, int? total) =>
        onProgress((step: step, done: done, total: total));

    final pieces = WindowsPieces(
      image,
      folders.pieces,
      sums: hashes,
      pieceSize: pieceSize,
      source: HttpSource(
        Uri.parse(image.url),
        pause: pause,
        quiet: const Duration(seconds: 30),
      ),
      cancel: cancel,
      onProgress: (done, total) => step(WindowsStep.download, done, total),
    );
    try {
      if (!await pieces.open()) await removeTree(folders.unpacking);
      final again = await Directory(folders.unpacking).exists();
      step(again ? WindowsStep.check : WindowsStep.download, 0, null);
      await _unpack(cancel, pieces, (done, total) {
        if (pieces.complete) step(WindowsStep.unpack, done, total);
      });
    } on NetworkFailed catch (failure) {
      throw WindowsInstallFailed.network(failure);
    } on WrongPiece catch (wrong) {
      throw WindowsInstallFailed(WindowsProblem.checksum, details: '$wrong');
    } finally {
      await pieces.close();
    }
    final info = (build: image.build, installedAt: DateTime.now());
    await File(folders.about).writeAsString(
      jsonEncode({
        'build': info.build,
        'installedAt': info.installedAt.toUtc().toIso8601String(),
      }),
    );
    // From here on it's installed.
    await Directory(folders.unpacking).rename(folders.root);
    await discard();
    return info;
  }

  /// Room for the pieces that wait to be unpacked, and some to go on with.
  static const _spare = 800000000;

  /// What Windows takes in all while it's installed.
  static int spaceFor(WindowsImage image) => image.unpacked + _spare;

  Future<void> _checkSpace() async {
    // What an earlier install unpacked is there already.
    final had = await downloaded() / image.download * image.unpacked;
    final int needed = spaceFor(image) - min(had.round(), image.unpacked);
    final free = await space(folders.windows);
    if (free != null && free < needed) {
      throw WindowsInstallFailed(
        WindowsProblem.space,
        needed: needed,
        free: free,
      );
    }
  }

  Future<void> _unpack(
    InstallCancel cancel,
    WindowsPieces pieces,
    void Function(int done, int? total) progress,
  ) async {
    String? edition;
    await _run(['list', folders.pieces], cancel, pieces, (line) {
      edition ??= editionIn(line);
    });
    if (edition == null) {
      throw const WindowsInstallFailed(
        WindowsProblem.unpack,
        details: 'no edition',
      );
    }
    int? total;
    await _run(
      ['install', folders.pieces, edition!, folders.unpacking, '--resume'],
      cancel,
      pieces,
      (line) {
        switch (line.split(' ')) {
          case ['total', final bytes]:
            total = int.tryParse(bytes);
          case ['done', final bytes]:
            progress(int.tryParse(bytes) ?? 0, total);
        }
      },
    );
    final proof = File('${folders.unpacking}/Windows/System32/ntdll.dll');
    if (!await proof.exists()) {
      throw const WindowsInstallFailed(
        WindowsProblem.unpack,
        details: 'no ntdll.dll',
      );
    }
  }

  /// The number of the edition Otter installs, if [line] of the unpacker's
  /// list is about it: Pro, for ARM (12), to be used rather than set up.
  static String? editionIn(String line) => switch (line.split('\t')) {
    [final index, 'Professional', _, _, '12', _, 'Client', ...] => index,
    _ => null,
  };

  /// Runs the unpacker, brings it the [pieces] it asks for, and gives [each]
  /// other line it prints.
  Future<void> _run(
    List<String> arguments,
    InstallCancel cancel,
    WindowsPieces pieces,
    void Function(String line) each,
  ) async {
    cancel.check();
    final Process process;
    try {
      process = await Process.start(unpacker, arguments);
    } on ProcessException catch (error) {
      throw WindowsInstallFailed(WindowsProblem.unpack, details: error.message);
    }
    void stop() => process.kill(ProcessSignal.sigkill);
    cancel.addHook(stop);
    if (cancel.isCancelled) stop();
    // It may be gone by the time a piece comes.
    process.stdin.done.ignore();
    pieces.attach(process.stdin.writeln);
    Object? missing;
    unawaited(
      pieces.failed.then<void>(
        (_) {},
        onError: (Object failure) {
          missing ??= failure;
          stop();
        },
      ),
    );
    var error = '';
    try {
      unawaited(process.stderr.drain<void>());
      await for (final line
          in process.stdout
              .transform(const Utf8Decoder(allowMalformed: true))
              .transform(const LineSplitter())) {
        if (line.startsWith('error ')) {
          error = line.substring(6);
        } else if (!pieces.take(line)) {
          each(line);
        }
      }
      final code = await process.exitCode;
      cancel.check();
      if (missing case final failure?) {
        await reachNetwork(() => throw failure);
      }
      if (code != 0 || error.isNotEmpty) {
        throw WindowsInstallFailed(
          WindowsProblem.unpack,
          details: error.isEmpty ? 'exit code $code' : error,
        );
      }
    } finally {
      cancel.removeHook(stop);
      pieces.attach((_) {});
      unawaited(process.stdin.close().then<void>((_) {}, onError: (_) {}));
    }
  }

  @override
  Future<void> discard() async {
    await removeTree(folders.unpacking);
    await removeTree(folders.pieces);
  }

  @override
  Future<void> remove() async {
    await discard();
    await removeTree(folders.removing);
    // In one step, so half of it never counts as installed.
    final root = Directory(folders.root);
    if (await root.exists()) await root.rename(folders.removing);
    await removeTree(folders.windows);
  }
}
