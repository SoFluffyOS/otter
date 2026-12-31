/// Where Otter keeps Windows, below its own data folder.
class WindowsFolders {
  const WindowsFolders(this.data);

  final String data;

  String get windows => '$data/windows';

  /// Windows' drive C. It's there only when it's whole.
  String get root => '$windows/rootfs';

  /// Windows while it's unpacked. What a stopped install left there is used.
  String get unpacking => '$windows/rootfs.new';

  /// Windows while it's deleted.
  String get removing => '$windows/rootfs.old';

  /// The pieces of Microsoft's image that are being unpacked.
  String get pieces => '$windows/pieces';

  /// Where Otter 0.2 kept the whole image. It isn't used any more.
  String get oldImage => '$windows/windows.esd';

  /// What is installed, and since when.
  String get about => '$windows/installed.json';
  String get temporary => '$windows/tmp';
  String get log => '$windows/engine.log';

  /// The programs Windows has, as the engine's shell writes them down.
  String get programs => '$root/ProgramData/PocketNT/programs.txt';

  /// A file every Windows has.
  String get proof => '$root/Windows/System32/ntdll.dll';
}
