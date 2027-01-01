import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';

export 'platform_files_web.dart'
    if (dart.library.io) 'platform_files_io.dart'
    show loadPlatformFiles;

/// The storage Files shows on this platform, and how its files open.
abstract class PlatformFiles {
  List<FileSource> get sources;

  /// The folder Notes keeps its files in, one that Files shows.
  String get notes;

  /// The folders Files shows now, for Debian to have as well.
  HostFolders get folders;

  /// The phone's storage and its memory cards, for Windows programs to have
  /// as drives.
  List<WindowsDrive> get drives;

  /// Opens [file] in another app. False keeps it in Otter's preview.
  Future<bool> open(FileRef file);

  /// What **Open with** lists for [file] besides Otter's own programs: the
  /// system's choice of apps, also for what [open] leaves to Otter.
  List<FileProgram> programsFor(FileRef file) => const [];

  /// Sends files to another app. Null where the system has no such sheet.
  FileSharer? get share => null;

  /// Reports sources that still need permission, with a way to grant it.
  void attach(FileWorkspace workspace);

  /// Checks permissions again, such as when Otter returns to the front.
  Future<void> recheck();
}

/// Text Otter can show and copy into Notes stays in Otter. Everything else
/// goes to the app the system picks.
bool opensInOtter(FileRef file) =>
    file.entry.kind == FileKind.text || file.entry.kind == FileKind.code;
