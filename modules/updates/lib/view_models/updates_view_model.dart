import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_updates/models/release.dart';
import 'package:otter_updates/models/version.dart';
import 'package:otter_updates/services/release_feed.dart';
import 'package:otter_updates/services/update_installer.dart';
import 'package:otter_updates/services/update_preferences.dart';

/// Where an update is.
enum UpdatePhase {
  /// Nothing to tell since Otter started.
  idle,
  checking,

  /// This is the newest version.
  latest,

  /// A newer version is out.
  available,
  downloading,
  verifying,

  /// The system asks the person.
  confirming,
  failed;

  bool get isBusy => switch (this) {
    checking || downloading || verifying => true,
    _ => false,
  };
}

/// What went wrong.
enum UpdateProblem {
  /// GitHub couldn't be asked.
  check,

  /// The download didn't finish.
  download,

  /// Not enough free space.
  space,

  /// The file isn't the one that was released.
  checksum,

  /// The release has no file for this device, or no checksum for it.
  missing,

  /// The system didn't install it.
  install,
}

/// Asks once a day whether a newer Otter is out, and installs it when the
/// person says so. Nothing is downloaded before that.
class UpdatesViewModel extends ChangeNotifier {
  UpdatesViewModel({
    required String version,
    required this.feed,
    required this.preferences,
    required this.openPage,
    this.installer,
    Future<Directory> Function()? folder,
    this.free = freeBytes,
    DateTime Function()? clock,
  }) : version = OtterVersion.tryParse(version)!,
       _folder = folder,
       _clock = clock ?? DateTime.now,
       assert(installer == null || folder != null, 'Nowhere to download to');

  /// How often Otter asks by itself.
  static const interval = Duration(days: 1);

  /// How long it waits after it couldn't ask.
  static const _retry = Duration(hours: 6);

  /// The release's list of checksums.
  static const checksums = 'SHA256SUMS';

  /// The version that runs.
  final OtterVersion version;
  final ReleaseFeed feed;
  final UpdatePreferences preferences;

  /// Opens a web page outside Otter. False when that didn't work.
  final Future<bool> Function(Uri page) openPage;

  /// Null where the person installs Otter by hand.
  final UpdateInstaller? installer;

  /// The bytes free on the disk of a folder, or null where unknown.
  final Future<int?> Function(String path) free;
  final Future<Directory> Function()? _folder;
  final DateTime Function() _clock;

  UpdatePhase _phase = UpdatePhase.idle;
  UpdatePhase get phase => _phase;

  UpdateProblem? _problem;

  /// What went wrong, in [UpdatePhase.failed].
  UpdateProblem? get problem => _problem;

  OtterRelease? _release;

  /// The newer version that is out, if Otter knows of one.
  OtterRelease? get release => _release;

  double? _progress;

  /// How far the download is, from 0 to 1.
  double? get progress => _progress;

  bool _checks = true;

  /// Whether Otter asks by itself.
  bool get checks => _checks;

  /// The version the person knows about, so no notice tells them again.
  String? _known;

  /// The newer version, while the person hasn't heard of it.
  OtterRelease? get news => switch (_release) {
    final release? when '${release.version}' != _known => release,
    _ => null,
  };

  DateTime? _lastCheck;
  DateTime? _lastFailure;
  Timer? _timer;
  InstallCancel? _cancel;
  int _handed = 0;
  bool _disposed = false;

  /// Reads what is kept, and from then on asks when it's time. The first
  /// time is a day after Otter's first start: opening it for the first time
  /// never goes online.
  Future<void> start() async {
    _read(await _kept());
    if (_disposed) return;
    if (_lastCheck == null) {
      _lastCheck = _clock();
      _save();
    }
    if (_release != null) _phase = UpdatePhase.available;
    _tell();
    unawaited(_clean());
    _timer = Timer.periodic(const Duration(hours: 1), (_) => checkIfDue());
    await checkIfDue();
  }

  /// Asks when the last time was a day ago, unless the person turned that
  /// off.
  Future<void> checkIfDue() async {
    bool since(DateTime? time, Duration wait) =>
        // A clock that was set back must not stop it for good.
        time == null || _clock().difference(time).abs() >= wait;
    // Before start read what's kept, there's no telling.
    if (_timer == null || !_checks) return;
    if (!since(_lastCheck, interval) || !since(_lastFailure, _retry)) return;
    await _check(quiet: true);
  }

  /// Asks now, because the person wants to know.
  Future<void> check() => _check(quiet: false);

  Future<void> _check({required bool quiet}) async {
    if (_phase.isBusy || _phase == UpdatePhase.confirming) return;
    final before = (_phase, _problem);
    // One that runs by itself doesn't show.
    if (!quiet) _go(UpdatePhase.checking);
    try {
      final newest = await feed.latest();
      if (_disposed) return;
      _lastCheck = _clock();
      _lastFailure = null;
      _release = newest.version > version ? newest : null;
      if (!quiet) _known = _release?.version.toString() ?? _known;
      _save();
      // An install may have started meanwhile, from what was known before.
      if (quiet && _phase != before.$1) return _tell();
      _go(_release == null ? UpdatePhase.latest : UpdatePhase.available);
    } on NetworkFailed {
      if (_disposed) return;
      _lastFailure = _clock();
      if (!quiet) _fail(UpdateProblem.check);
    }
  }

  /// Turns asking by itself on or off.
  void turnChecks({required bool on}) {
    if (_checks == on) return;
    _checks = on;
    _save();
    _tell();
    if (on) unawaited(checkIfDue());
  }

  /// The person saw the notice about [news], or cleared it.
  void heard() {
    final news = this.news;
    if (news == null) return;
    _known = '${news.version}';
    _save();
    _tell();
  }

  /// Downloads the new version, checks it and has the system install it.
  Future<void> install() async {
    final (installer, release) = (this.installer, _release);
    if (installer == null || release == null || _phase.isBusy) return;
    final package = release.files[installer.file];
    final sums = release.files[checksums];
    if (package == null || sums == null) return _fail(UpdateProblem.missing);
    final cancel = _cancel = InstallCancel();
    _progress = null;
    _go(UpdatePhase.downloading);
    heard();
    try {
      final to = File('${(await _folder!()).path}/${_name(release)}');
      final sum = checksumOf(installer.file, await feed.text(sums));
      cancel.check();
      if (sum == null) return _fail(UpdateProblem.missing);
      if (!await _fits(package, to)) return _fail(UpdateProblem.space);
      await feed.download(
        package,
        to,
        progress: (bytes) => _downloaded(bytes, package.size),
        cancel: cancel,
      );
      _go(UpdatePhase.verifying);
      if (await fileSha256(to.path, cancel: cancel) != sum) {
        await to.delete();
        return _fail(UpdateProblem.checksum);
      }
      cancel.check();
      _cancel = null;
      if (_disposed) return;
      _go(UpdatePhase.confirming);
      final handed = ++_handed;
      final outcome = await installer.install(to);
      // The person asked for the prompt again: that one counts.
      if (handed != _handed || _phase != UpdatePhase.confirming) return;
      switch (outcome) {
        case UpdateOutcome.installed || UpdateOutcome.cancelled:
          _go(UpdatePhase.available);
        case UpdateOutcome.space:
          _fail(UpdateProblem.space);
        case UpdateOutcome.failed:
          _fail(UpdateProblem.install);
      }
    } on InstallCancelled {
      _go(UpdatePhase.available);
    } on NetworkFailed {
      _fail(UpdateProblem.download);
    } on FileSystemException {
      _fail(UpdateProblem.download);
    } finally {
      if (_cancel == cancel) _cancel = null;
    }
  }

  /// Stops the download. What came stays, so the next one goes on there.
  void cancel() => _cancel?.cancel();

  /// Opens the page of the new version, to download it by hand.
  Future<void> openRelease() async {
    if (_release case final release?) await openPage(release.page);
  }

  void _downloaded(int bytes, int size) {
    final next = size == 0 ? 1.0 : (bytes / size).clamp(0.0, 1.0);
    // Chunks are small, and the bar only shows so much.
    if (_progress case final before? when next < 1) {
      if ((next - before).abs() < .005) return;
    }
    _progress = next;
    _tell();
  }

  /// The system copies the file before it installs it.
  Future<bool> _fits(ReleaseFile package, File to) async {
    final have = await to.exists() ? await to.length() : 0;
    final left = await free(to.parent.path);
    return left == null || left >= package.size * 2 - have;
  }

  static String _name(OtterRelease release) => 'Otter-${release.version}.apk';

  /// Deletes downloads of versions that are no longer the newest, such as
  /// the one that runs now.
  Future<void> _clean() async {
    if (installer == null) return;
    final keep = switch (_release) {
      final release? => _name(release),
      null => null,
    };
    try {
      await for (final entry in (await _folder!()).list()) {
        if (entry is File && entry.uri.pathSegments.last != keep) {
          await entry.delete();
        }
      }
    } on FileSystemException {
      // Not there yet, or the system cleaned up.
    }
  }

  /// What was kept, or null when the device can't tell: Otter then goes on as
  /// on its first start.
  Future<String?> _kept() async {
    try {
      return await preferences.read();
    } catch (_) {
      return null;
    }
  }

  Future<void> _keep(String snapshot) async {
    try {
      await preferences.write(snapshot);
    } catch (_) {
      // Then it holds until Otter closes.
    }
  }

  void _read(String? snapshot) {
    try {
      final json = jsonDecode(snapshot ?? '{}');
      if (json is! Map) return;
      _checks = json['checks'] != false;
      if (json['checked'] case final String time) {
        _lastCheck = DateTime.tryParse(time);
      }
      if (json['known'] case final String known) _known = known;
      final release = OtterRelease.fromJson(json['release']);
      // After an update, it's the one that runs.
      if (release != null && release.version > version) _release = release;
    } on FormatException {
      // As on the first start.
    }
  }

  void _save() => unawaited(
    _keep(
      jsonEncode({
        'checks': _checks,
        'checked': ?_lastCheck?.toUtc().toIso8601String(),
        'known': ?_known,
        'release': ?_release?.toJson(),
      }),
    ),
  );

  void _fail(UpdateProblem problem) {
    _problem = problem;
    _phase = UpdatePhase.failed;
    _tell();
  }

  void _go(UpdatePhase phase) {
    _problem = null;
    _phase = phase;
    _tell();
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    cancel();
    super.dispose();
  }
}
