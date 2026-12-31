import 'dart:convert';
import 'dart:io';

import 'package:otter_install/otter_install.dart';
import 'package:otter_updates/models/release.dart';

/// Where Otter's releases come from.
abstract interface class ReleaseFeed {
  /// The newest release. Throws [NetworkFailed] when it can't be told.
  Future<OtterRelease> latest();

  /// The words in [file].
  Future<String> text(ReleaseFile file);

  /// Downloads [file] to [to], going on where an earlier download stopped.
  Future<void> download(
    ReleaseFile file,
    File to, {
    required void Function(int bytes) progress,
    required InstallCancel cancel,
  });
}

/// Otter's releases on GitHub. Its server learns what any website does, such
/// as the internet address, and that it's Otter who asks.
class GithubReleases implements ReleaseFeed {
  GithubReleases({Uri? api, Duration pause = const Duration(seconds: 3)})
    : _source = HttpSource(api ?? Uri.https('api.github.com'), pause: pause);

  static const _latest = '/repos/SoFluffyOS/otter/releases/latest';

  final HttpSource _source;

  @override
  Future<OtterRelease> latest() => reachNetwork(() async {
    final answer = await _source.fetch(_latest);
    try {
      final json = jsonDecode(utf8.decode(answer));
      if (OtterRelease.fromJson(json) case final release?) return release;
    } on FormatException {
      // The sign-in page of a network, for example.
    }
    throw const NetworkFailed(NetworkProblem.serverError);
  });

  @override
  Future<String> text(ReleaseFile file) => reachNetwork(
    () async =>
        utf8.decode(await _source.fetch('${file.url}'), allowMalformed: true),
  );

  @override
  Future<void> download(
    ReleaseFile file,
    File to, {
    required void Function(int bytes) progress,
    required InstallCancel cancel,
  }) => reachNetwork(
    () => _source.download(
      '${file.url}',
      to,
      size: file.size,
      progress: progress,
      cancel: cancel,
    ),
  );
}
