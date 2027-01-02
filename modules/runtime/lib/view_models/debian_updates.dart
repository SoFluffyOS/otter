import 'package:flutter/foundation.dart';
import 'package:otter_runtime/services/debian_folders.dart';
import 'package:otter_runtime/services/linux_runtime.dart';

/// Where updating Debian stands.
sealed class DebianUpdateState {
  const DebianUpdateState();
}

/// Nothing was asked for yet.
class DebianUpdatesIdle extends DebianUpdateState {
  const DebianUpdatesIdle();
}

/// Looking for updates and downloading them, which can stop at any time.
class DebianUpdatesDownloading extends DebianUpdateState {
  const DebianUpdatesDownloading([this.activity = '']);

  /// What apt printed last.
  final String activity;
}

/// Putting them in place. It can't stop: a package would be left half done.
class DebianUpdatesInstalling extends DebianUpdateState {
  const DebianUpdatesInstalling([this.activity = '']);

  /// What apt printed last.
  final String activity;
}

/// The last run brought in [count] packages.
class DebianUpdatesDone extends DebianUpdateState {
  const DebianUpdatesDone(this.count);

  final int count;
}

class DebianUpdatesFailed extends DebianUpdateState {
  const DebianUpdatesFailed(this.details);

  /// The last lines apt printed.
  final String details;
}

/// Updates Debian and the programs in it with apt, as
/// `apt update && apt upgrade` does in the Terminal.
class DebianUpdates extends ChangeNotifier {
  DebianUpdates(this.debian);

  /// Debian, to run apt in.
  final LinuxRuntime debian;

  static const _downloaded = 'otter: downloaded';

  /// Finishes what an update that was cut off left behind, then downloads
  /// all of it before the first package changes. A list that can't be read
  /// is a failure, not a Debian without updates. A settings file the person
  /// changed stays theirs.
  static const command =
      'export DEBIAN_FRONTEND=noninteractive LC_ALL=C; '
      'dpkg --force-confdef --force-confold --configure -a && '
      'apt-get -o APT::Update::Error-Mode=any update && '
      'apt-get -y --with-new-pkgs --download-only upgrade && '
      "echo '$_downloaded' && "
      'apt-get -y --with-new-pkgs --no-download '
      '-o Dpkg::Options::=--force-confdef '
      '-o Dpkg::Options::=--force-confold upgrade && '
      'apt-get clean';

  DebianUpdateState get state => _state;
  DebianUpdateState _state = const DebianUpdatesIdle();

  bool get running =>
      _state is DebianUpdatesDownloading || _state is DebianUpdatesInstalling;

  RuntimeRun? _run;
  bool _cancelled = false;
  bool _disposed = false;

  static final _summary = RegExp(r'^(\d+) upgraded, ');

  /// Gets the updates and installs them.
  Future<void> start() async {
    if (running) return;
    _cancelled = false;
    _change(const DebianUpdatesDownloading());
    final tail = <String>[];
    var count = 0;
    final run = _run = debian.run(command, folder: debianHome);
    await for (final line in run.output) {
      final text = line.text.trim();
      if (line.partial || text.isEmpty) continue;
      if (text == _downloaded) {
        _change(const DebianUpdatesInstalling());
        continue;
      }
      if (_summary.firstMatch(text) case final match?) {
        count = int.parse(match[1]!);
      }
      tail.add(text);
      if (tail.length > 8) tail.removeAt(0);
      _change(
        _state is DebianUpdatesInstalling
            ? DebianUpdatesInstalling(text)
            : DebianUpdatesDownloading(text),
      );
    }
    final code = await run.exitCode;
    _run = null;
    _change(switch (code) {
      0 => DebianUpdatesDone(count),
      _ when _cancelled => const DebianUpdatesIdle(),
      _ => DebianUpdatesFailed(tail.join('\n')),
    });
  }

  /// Stops looking and downloading. Once packages are being installed, it
  /// does nothing.
  void cancel() {
    if (_state is! DebianUpdatesDownloading) return;
    _cancelled = true;
    _run?.stop();
  }

  /// Forgets the last run, for a Debian that is no more.
  void reset() {
    if (!running) _change(const DebianUpdatesIdle());
  }

  void _change(DebianUpdateState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _run?.stop();
    super.dispose();
  }
}
