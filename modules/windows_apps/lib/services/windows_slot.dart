import 'package:otter_programs/otter_programs.dart';
import 'package:otter_windows_apps/services/windows_window.dart';

/// Where a Windows program shows, or what kept it from starting.
class WindowsSlot extends ProgramSlot<WindowsWindow> {
  WindowsSlot(super.name, {super.window, this._missing, this.startAgain});

  /// The file Windows lacks for the program, which so couldn't start.
  String? get missing => _missing;
  String? _missing;
  set missing(String? value) {
    if (value == _missing) return;
    _missing = value;
    notifyListeners();
  }

  /// Whether no program in Windows opens the file this waits for.
  bool get unknown => _unknown;
  bool _unknown = false;
  set unknown(bool value) {
    if (value == _unknown) return;
    _unknown = value;
    notifyListeners();
  }

  /// Starts the program once more, or null when it was started from
  /// somewhere in Windows, where Otter can't.
  void Function()? startAgain;

  /// Whether Windows has what was [missing] now, for a program without
  /// [startAgain].
  bool get repaired => _repaired;
  bool _repaired = false;

  /// Windows has what was [missing] now.
  void repair() {
    if (startAgain case final startAgain?) return startAgain();
    _repaired = true;
    notifyListeners();
  }
}
