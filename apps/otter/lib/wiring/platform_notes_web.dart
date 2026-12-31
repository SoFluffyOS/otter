import 'package:otter/wiring/platform_files.dart';
import 'package:otter_desktop/otter_desktop.dart';

/// A browser has no folder for notes: they stay in memory.
NoteStore? loadPlatformNotes(PlatformFiles? files) => null;
