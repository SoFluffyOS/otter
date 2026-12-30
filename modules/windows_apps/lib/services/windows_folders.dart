/// Where Otter keeps Windows, below its own data folder.
class WindowsFolders {
  const WindowsFolders(this.data);

  final String data;

  String get windows => '$data/windows';

  /// Windows' drive C. It's there only when it's whole.
  String get root => '$windows/rootfs';

  /// Windows while it's unpacked.
  String get unpacking => '$windows/rootfs.new';

  /// Windows while it's deleted.
  String get removing => '$windows/rootfs.old';

  /// Microsoft's image, or the part of it that has come.
  String get image => '$windows/windows.esd';

  /// What is installed, and since when.
  String get about => '$windows/installed.json';
  String get temporary => '$windows/tmp';
  String get log => '$windows/engine.log';

  /// The programs Windows has, as the engine's shell writes them down.
  String get programs => '$root/ProgramData/PocketNT/programs.txt';

  /// A file every Windows has.
  String get proof => '$root/Windows/System32/ntdll.dll';
}
