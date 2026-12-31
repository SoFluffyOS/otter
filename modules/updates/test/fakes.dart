import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_updates/otter_updates.dart';

const apk = 'Otter-android.apk';
const content = [1, 2, 3, 4, 5, 6, 7, 8];

OtterRelease release(
  String version, {
  String notes = '### Added\n\n- **Updates**: Otter installs `them`.',
  Set<String> files = const {apk, UpdatesViewModel.checksums},
}) => OtterRelease(
  version: OtterVersion.tryParse(version)!,
  notes: notes,
  page: Uri.parse('https://example.com/v$version'),
  files: {
    for (final name in files)
      name: (
        url: Uri.parse('https://example.com/$version/$name'),
        size: content.length,
      ),
  },
);

class FakeFeed implements ReleaseFeed {
  OtterRelease newest = release('0.3.0');
  bool offline = false;
  int asked = 0;
  int downloads = 0;

  /// What the server has for the file.
  List<int> bytes = content;
  late String sums = '${sha256.convert(content)}  $apk\n';

  /// Runs in the middle of a download.
  Future<void> Function()? during;

  @override
  Future<OtterRelease> latest() async {
    asked++;
    if (offline) throw const NetworkFailed(NetworkProblem.unreachable);
    return newest;
  }

  @override
  Future<String> text(ReleaseFile file) async => sums;

  @override
  Future<void> download(
    ReleaseFile file,
    File to, {
    required void Function(int bytes) progress,
    required InstallCancel cancel,
  }) async {
    downloads++;
    await to.parent.create(recursive: true);
    progress(4);
    await during?.call();
    cancel.check();
    if (offline) throw const NetworkFailed(NetworkProblem.unreachable);
    await to.writeAsBytes(bytes);
    progress(8);
  }
}

class FakeInstaller implements UpdateInstaller {
  final packages = <String>[];
  final waiting = <Completer<UpdateOutcome>>[];

  @override
  String get file => apk;

  @override
  Future<UpdateOutcome> install(File package) {
    packages.add(package.uri.pathSegments.last);
    // As Android does, one at a time.
    if (waiting.lastOrNull case final last? when !last.isCompleted) {
      last.complete(UpdateOutcome.cancelled);
    }
    waiting.add(Completer());
    return waiting.last.future;
  }
}
