import 'package:otter_runtime/l10n/l10n.dart';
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

/// What an install is doing within its step, for the line under the bar.
enum InstallActivity {
  starting,

  /// Reaching the mirror named in the subject.
  downloadingFrom,
  downloading,
  unpacking,
  settingUp,
  finishing,
}

/// How far an install has come. [fraction] is of the current step, or null
/// when it can't be told. [subject] is what [activity] works on: a
/// package, the mirror, Debian itself, or nothing.
typedef InstallProgress = ({
  InstallStep step,
  double? fraction,
  InstallActivity activity,
  String subject,
});

/// An install that stopped because the person asked it to.
class InstallCancelled implements Exception {
  const InstallCancelled();

  @override
  String toString() => 'The install was cancelled.';
}

/// What went wrong installing or removing Debian.
enum InstallProblem {
  /// Debian's servers couldn't be reached.
  unreachable,

  /// Debian's servers stopped answering.
  timeout,

  /// Debian's servers answered with an error.
  serverError,

  /// The mirror has nothing for the architecture in the subject.
  noPackages,

  /// The file in the subject didn't match its checksum.
  checksum,

  /// Debian's `InRelease` isn't signed by Debian's archive key.
  signature,

  /// The disk is too full. The subject is the bytes needed and the bytes
  /// free, as "needed/free".
  space,

  /// The package in the subject couldn't be unpacked.
  unpack,

  /// Setting up failed with the exit code in the subject.
  setup,

  /// Debian lacks the packages in the subject.
  missingPackage,

  /// Removing failed.
  remove,

  /// Anything else.
  unexpected;

  /// What the person reads, in the language on screen.
  String describe(String subject) {
    final l10n = runtimeL10n();
    return switch (this) {
      unreachable => l10n.linuxProblemUnreachable,
      timeout => l10n.linuxProblemTimeout,
      serverError => l10n.linuxProblemServerError,
      noPackages => l10n.linuxProblemNoPackages(subject),
      checksum => l10n.linuxProblemChecksum(subject),
      signature => l10n.linuxProblemSignature,
      space => switch (subject.split('/').map(int.tryParse).toList()) {
        [final needed?, final free?] => l10n.linuxProblemSpace(
          linuxSize(l10n, needed),
          linuxSize(l10n, free),
        ),
        _ => l10n.linuxProblemUnexpected,
      },
      unpack => l10n.linuxProblemUnpack(subject),
      setup => l10n.linuxProblemSetup(subject),
      missingPackage => l10n.linuxProblemMissingPackage(subject),
      remove => l10n.linuxProblemRemove,
      unexpected => l10n.linuxProblemUnexpected,
    };
  }
}

/// An install that went wrong, with what the person should read.
class InstallFailed implements Exception {
  const InstallFailed(this.problem, {this.subject = '', this.details = ''});

  final InstallProblem problem;

  /// What [problem] names, such as a package or an exit code.
  final String subject;

  /// What the person reads, in the language on screen.
  String get message => problem.describe(subject);

  /// What went wrong in the system's own words: the last lines of the
  /// log, or the network error.
  final String details;

  @override
  String toString() {
    final what = subject.isEmpty ? problem.name : '${problem.name}: $subject';
    return details.isEmpty ? what : '$what\n$details';
  }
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

  /// Debian's [debianRuntimeFolder], which holds the Wayland socket that
  /// programs with windows connect to.
  String get run => '$linux/run';

  /// Debian's `/dev/shm`, for memory programs share by name.
  String get sharedMemory => '$linux/shm';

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
