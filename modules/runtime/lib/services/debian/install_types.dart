import 'package:otter_runtime/services/debian/package_index.dart';

/// What an install would fetch: Debian's minimal base and what it needs.
class DebianPlan {
  const DebianPlan({
    required this.suite,
    required this.architecture,
    required this.packages,
  });

  final String suite;
  final String architecture;
  final List<DebianPackage> packages;

  int get downloadBytes => packages.fold(0, (sum, p) => sum + p.size);

  int get installedBytes =>
      packages.fold(0, (sum, p) => sum + p.installedKiB * 1024);
}

/// An installed Debian, as the marker beside it records it.
class DebianInfo {
  const DebianInfo({
    required this.suite,
    required this.architecture,
    required this.installedAt,
    required this.packages,
    required this.installedBytes,
  });

  static DebianInfo? fromJson(Object? json) {
    if (json case {
      'suite': final String suite,
      'architecture': final String architecture,
      'installedAt': final String installedAt,
      'packages': final int packages,
      'installedBytes': final int installedBytes,
    }) {
      final at = DateTime.tryParse(installedAt);
      if (at == null) return null;
      return DebianInfo(
        suite: suite,
        architecture: architecture,
        installedAt: at,
        packages: packages,
        installedBytes: installedBytes,
      );
    }
    return null;
  }

  final String suite;
  final String architecture;
  final DateTime installedAt;
  final int packages;
  final int installedBytes;

  Map<String, Object> toJson() => {
    'suite': suite,
    'architecture': architecture,
    'installedAt': installedAt.toUtc().toIso8601String(),
    'packages': packages,
    'installedBytes': installedBytes,
  };
}

/// The parts of an install, in order.
enum InstallStep { packageList, download, unpack, configure, finish }

/// How far an install has come. [fraction] is of the current step, or null
/// when it can't be told.
typedef InstallProgress = ({InstallStep step, double? fraction, String detail});

/// An install that stopped because the person asked it to.
class InstallCancelled implements Exception {
  const InstallCancelled();

  @override
  String toString() => 'The install was cancelled.';
}

/// An install that went wrong, with what the person should read.
class InstallFailed implements Exception {
  const InstallFailed(this.message, {this.details = ''});

  final String message;

  /// What went wrong in the system's own words: the last lines of the
  /// log, or the network error.
  final String details;

  @override
  String toString() => details.isEmpty ? message : '$message\n$details';
}

/// Lets an install be stopped from outside.
class InstallCancel {
  bool _cancelled = false;
  final _hooks = <void Function()>[];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final hook in List.of(_hooks)) {
      hook();
    }
  }

  /// Throws once [cancel] was called.
  void check() {
    if (_cancelled) throw const InstallCancelled();
  }

  /// Calls [hook] on [cancel], until [removeHook].
  void addHook(void Function() hook) => _hooks.add(hook);

  void removeHook(void Function() hook) => _hooks.remove(hook);
}

/// The folders Otter keeps Linux in, under its own [home].
class LinuxFolders {
  LinuxFolders(String home) : linux = '$home/linux';

  final String linux;

  /// The installed root.
  String get root => '$linux/debian';

  /// Where an install is put together before it takes [root]'s place.
  String get staging => '$linux/staging';

  /// PRoot's own files.
  String get tmp => '$linux/tmp';

  /// Stand-ins for the `/proc` files the device hides.
  String get fakeProc => '$linux/proc/';

  /// Records what is installed.
  String get marker => '$linux/debian.json';

  /// What the last install printed.
  String get log => '$linux/install.log';
}

/// Puts Debian on the device and takes it off again.
abstract interface class LinuxInstaller {
  /// Where the packages come from, as a person reads it.
  String get source;

  /// What Debian asks to look up names.
  List<String> get nameservers;

  /// What is installed, or null.
  Future<DebianInfo?> installed();

  /// Reads the index and works out what to fetch.
  Future<DebianPlan> plan({InstallCancel? cancel});

  /// Fetches, unpacks and sets up [plan].
  Future<DebianInfo> install(
    DebianPlan plan, {
    void Function(InstallProgress progress)? onProgress,
    InstallCancel? cancel,
  });

  /// Deletes what was installed.
  Future<void> remove();

  void close();
}
