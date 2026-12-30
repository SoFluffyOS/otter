/// What Windows needs to run here.
typedef WindowsSetup = ({String libraries, String data, bool fit});

/// A browser runs no Windows programs.
Future<WindowsSetup?> locateWindows() async => null;
