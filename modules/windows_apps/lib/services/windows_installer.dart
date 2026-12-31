import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:otter_install/otter_install.dart';
import 'package:otter_windows_apps/services/windows_folders.dart';
import 'package:otter_windows_apps/services/windows_image.dart';

/// Which Windows is installed, and since when.
typedef WindowsInfo = ({String build, DateTime installedAt});

/// What an install does, in order.
enum WindowsStep { download, check, unpack }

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

  /// How much of the image an earlier install left, in bytes.
  Future<int> downloaded();

  /// Downloads the image, checks it and unpacks it. Cancelled, it keeps
  /// what it downloaded for the next time.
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
    this.image = WindowsImage.english,
    this.space = freeBytes,
    this.pause = const Duration(seconds: 3),
  });

  final WindowsFolders folders;

  /// The engine's program that reads the image.
  final String unpacker;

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
    final file = File(folders.image);
    return await file.exists() ? await file.length() : 0;
  }

  @override
  Future<WindowsInfo> install({
    required InstallCancel cancel,
    required void Function(WindowsProgress progress) onProgress,
  }) async {
    await _clear();
    await _checkSpace();
    cancel.check();
    void step(WindowsStep step, int done, int? total) =>
        onProgress((step: step, done: done, total: total));

    final file = File(folders.image);
    final source = HttpSource(Uri.parse(image.url), pause: pause);
    try {
      await reachNetwork(
        () => source.download(
          image.url,
          file,
          size: image.size,
          cancel: cancel,
          progress: (bytes) => step(WindowsStep.download, bytes, image.size),
        ),
      );
    } on NetworkFailed catch (failure) {
      throw WindowsInstallFailed.network(failure);
    } finally {
      source.close();
    }

    step(WindowsStep.check, 0, image.size);
    final sum = await fileSha256(
      file.path,
      cancel: cancel,
      progress: (bytes) => step(WindowsStep.check, bytes, image.size),
    );
    if (sum != image.sha256) {
      await discard();
      throw const WindowsInstallFailed(WindowsProblem.checksum);
    }

    step(WindowsStep.unpack, 0, null);
    try {
      await _unpack(cancel, (done, total) {
        step(WindowsStep.unpack, done, total);
      });
    } on Object {
      await _clear();
      rethrow;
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

  Future<void> _checkSpace() async {
    final needed = image.size - await downloaded() + image.unpacked;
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
    void Function(int done, int? total) progress,
  ) async {
    String? edition;
    await _run(['list', folders.image], cancel, (line) {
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
      ['install', folders.image, edition!, folders.unpacking],
      cancel,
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

  /// Runs the unpacker and gives [each] line it prints.
  Future<void> _run(
    List<String> arguments,
    InstallCancel cancel,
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
    var error = '';
    try {
      unawaited(process.stderr.drain<void>());
      await for (final line
          in process.stdout
              .transform(const Utf8Decoder(allowMalformed: true))
              .transform(const LineSplitter())) {
        if (line.startsWith('error ')) {
          error = line.substring(6);
        } else {
          each(line);
        }
      }
      final code = await process.exitCode;
      cancel.check();
      if (code != 0 || error.isNotEmpty) {
        throw WindowsInstallFailed(
          WindowsProblem.unpack,
          details: error.isEmpty ? 'exit code $code' : error,
        );
      }
    } finally {
      cancel.removeHook(stop);
    }
  }

  /// Deletes what an install or a removal that was cut off left.
  Future<void> _clear() async {
    await removeTree(folders.unpacking);
    await removeTree(folders.removing);
  }

  @override
  Future<void> discard() async {
    final file = File(folders.image);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<void> remove() async {
    await _clear();
    // In one step, so half of it never counts as installed.
    final root = Directory(folders.root);
    if (await root.exists()) await root.rename(folders.removing);
    await removeTree(folders.windows);
  }
}
