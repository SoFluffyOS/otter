import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:otter_windows_apps/services/host_messages.dart';
import 'package:otter_windows_apps/services/windows_window.dart';

/// The programs every Windows has, offered before Windows ran for the
/// first time and listed what else there is.
enum BuiltInProgram {
  explorer('explorer.exe'),
  notepad('notepad.exe'),
  commandPrompt('cmd.exe');

  const BuiltInProgram(this.file);

  final String file;

  /// What starts it, with tabs between its parts. Windows' shell gives the
  /// command prompt the console it shows itself in. File Explorer opens a
  /// folder only once there is a shell: before, it tries to be the shell
  /// itself, and ends. Notepad need not wait.
  String get command => switch (this) {
    explorer => shellStart(r'C:\Windows\explorer.exe'),
    notepad => file,
    commandPrompt => shellStart(r'C:\Windows\System32\cmd.exe'),
  };
}

/// Has Windows' shell open [path], as from its Start menu.
String shellStart(String path) => 'pntshell.exe\tstart\t$path';

/// A program installed in Windows.
class WindowsProgram {
  const WindowsProgram({
    required this.path,
    required this.target,
    required this.name,
    this.icon,
  });

  /// What to open, a shortcut mostly.
  final String path;

  /// The program whose window shows then. For a game that Steam starts, the
  /// folder it's in, with a backslash at the end.
  final String target;

  /// Its name, as Windows gives it.
  final String name;
  final WindowsIcon? icon;

  /// The file name of [target], in lower case. Empty for a game.
  String get file => windowsFileName(target);

  /// The folder of a game that Steam starts, in lower case, or null for any
  /// other program.
  String? get gameFolder => target.endsWith(r'\') ? target.toLowerCase() : null;

  /// The folder [target] is in, with a backslash at the end and in lower
  /// case. Null for a game that Steam starts, and in the folders of Windows
  /// and of all programs, which say nothing about who belongs together.
  String? get folder {
    if (gameFolder != null) return null;
    final lower = target.toLowerCase();
    final folder = lower.substring(0, lower.lastIndexOf(r'\') + 1);
    return folder.startsWith(r'c:\windows\') || _shared.hasMatch(folder)
        ? null
        : folder;
  }

  /// A drive, the folders of programs, and those a person keeps files in.
  static final _shared = RegExp(
    r'^$|^[a-z]:\\$|^[a-z]:\\program files( \([a-z0-9]+\))?\\$'
    r'|^[a-z]:\\users\\[^\\]+\\([^\\]+\\)?$',
  );

  @override
  bool operator ==(Object other) =>
      other is WindowsProgram &&
      other.path == path &&
      other.target == target &&
      other.name == name;

  @override
  int get hashCode => Object.hash(path, target, name);
}

/// Reads the list Windows' shell wrote: a line for each program, with what
/// to open, the program behind it, its name and its icon between tabs.
/// Empty for a list of another version.
List<WindowsProgram> parsePrograms(String text) {
  final lines = const LineSplitter().convert(text);
  if (lines.isEmpty || lines.first != '1') return const [];
  final programs = <WindowsProgram>[];
  for (final line in lines.skip(1)) {
    final parts = line.split('\t');
    if (parts.length < 4 || parts[0].isEmpty || parts[2].isEmpty) continue;
    final [size, ...hex] = parts[3].split(' ');
    programs.add(
      WindowsProgram(
        path: parts[0],
        target: parts[1],
        name: parts[2],
        icon: hex.isEmpty
            ? null
            : WindowsIcon.parse(int.tryParse(size), hex.first),
      ),
    );
  }
  return programs;
}

/// The programs in the list at [path], which Windows writes while it runs.
class WindowsPrograms extends ChangeNotifier {
  WindowsPrograms(this.path);

  final String path;
  bool _disposed = false;

  List<WindowsProgram> get programs => _programs;
  List<WindowsProgram> _programs = const [];

  /// Whether the program at [path] is one of these or in every Windows.
  bool has(String path) {
    final file = windowsFileName(path);
    return BuiltInProgram.values.any((program) => program.file == file) ||
        _programs.any(
          (program) => switch (program.gameFolder) {
            final folder? => path.toLowerCase().startsWith(folder),
            null => program.file == file,
          },
        );
  }

  /// When the list was last written, or null without one.
  DateTime? get written => _written;
  DateTime? _written;

  /// Reads the list if it changed since. Whether it did.
  Future<bool> load() async {
    final file = File(path);
    DateTime? written;
    var programs = const <WindowsProgram>[];
    try {
      final stat = await file.stat();
      if (stat.type == FileSystemEntityType.file) {
        written = stat.modified;
        if (written == _written) return false;
        // Icons make it long, so it's read beside the interface.
        programs = await compute(parsePrograms, await file.readAsString());
      }
    } on Exception {
      written = null;
    }
    if (_disposed || (written == null && _written == null)) return false;
    _written = written;
    _programs = programs;
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
