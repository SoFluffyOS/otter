/// A folder of the device that Windows has as a drive.
class WindowsDrive {
  const WindowsDrive(this.path, this.label);

  /// Where it is on the device.
  final String path;

  /// The drive's name in Windows, in the language on screen.
  final String label;
}

/// The device's files in Windows: its storage as drive D, memory cards
/// after it, and everything else Otter can read on drive Z.
class WindowsDrives {
  WindowsDrives(this._now);

  /// What there is to give now.
  final List<WindowsDrive> Function() _now;

  /// What the Windows that runs was given, by the drive's letter.
  Map<String, String>? _given;

  /// As many as the engine takes.
  static const _most = 4;
  static const _letters = ['D', 'E', 'F', 'G'];

  /// The engine's arguments for a Windows that starts now.
  List<String> take() {
    // The engine reads LETTER=FOLDER=NAME.
    final drives = [
      for (final drive in _now())
        if (!drive.path.contains('=')) drive,
    ].take(_most).toList();
    _given = {for (final (i, drive) in drives.indexed) _letters[i]: drive.path};
    return [
      for (final (i, drive) in drives.indexed) ...[
        '--drive',
        '${_letters[i]}=${drive.path}=${drive.label}',
      ],
    ];
  }

  /// Where Windows has the file at [path] on the device. Null when its name
  /// can't be one in Windows.
  String? pathOf(String path) {
    if (!path.startsWith('/') || _unfit.hasMatch(path)) return null;
    final given =
        _given ??
        {
          for (final (i, drive) in _now().take(_most).indexed)
            _letters[i]: drive.path,
        };
    for (final MapEntry(key: letter, value: folder) in given.entries) {
      if (path.startsWith('$folder/')) {
        return '$letter:${path.substring(folder.length).replaceAll('/', r'\')}';
      }
    }
    return 'Z:${path.replaceAll('/', r'\')}';
  }

  /// Characters no name in Windows has, and a part that ends in a dot or a
  /// space, which Windows would leave out.
  static final _unfit = RegExp(r'[\x00-\x1f\\:*?"<>|]|[. ](/|$)');
}
