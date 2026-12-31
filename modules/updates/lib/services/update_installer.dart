import 'dart:io';

/// How an install by the system ended.
enum UpdateOutcome {
  /// It's in place. The system usually ends Otter before it can say so.
  installed,

  /// The person said no, or left.
  cancelled,

  /// There's not enough free space.
  space,

  /// The system refused, such as for another signing key.
  failed,
}

/// Has the system install Otter's new version.
abstract interface class UpdateInstaller {
  /// The release's file for this device.
  String get file;

  /// Hands [package] to the system, which asks the person first. An earlier
  /// call that still waits for them ends as [UpdateOutcome.cancelled].
  Future<UpdateOutcome> install(File package);
}
