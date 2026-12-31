/// Where PRoot is on this device. On Android it ships in the APK's native
/// libraries, the only place an app may run programs from.
class ProotBinary {
  const ProotBinary(
    this.executable, {
    this.loader,
    this.loader32,
    this.extra = const {},
    this.linkToSymlink = true,
    this.fakeProc = false,
  });

  final String executable;

  /// The loader PRoot runs programs through, when it isn't built in.
  final String? loader;

  /// The loader for 32-bit programs, when there is one.
  final String? loader32;

  /// More of PRoot's settings, such as `PROOT_NO_SECCOMP=1` where its
  /// seccomp shortcut crashes programs.
  final Map<String, String> extra;

  /// Turns hard links into symlinks, for storage that refuses hard links,
  /// as Android's app storage does. Needs a PRoot whose extension works,
  /// such as Termux's fork.
  final bool linkToSymlink;

  /// Binds stand-ins over the `/proc` files the device keeps from apps, as
  /// Android does.
  final bool fakeProc;

  /// What PRoot reads from its environment, with [tmp] for its own files.
  Map<String, String> environment(String tmp) => {
    'PROOT_TMP_DIR': tmp,
    'PROOT_LOADER': ?loader,
    'PROOT_LOADER_32': ?loader32,
    ...extra,
  };
}

/// What a device needs for Debian: PRoot, Debian's name for its processor
/// and a folder of Otter's own to keep Linux in. [graphics] is the program
/// that draws on the graphics chip for Debian, where Otter has one.
typedef LinuxSetup = ({
  ProotBinary proot,
  String architecture,
  String data,
  String? graphics,
});
