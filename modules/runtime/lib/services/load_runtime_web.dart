import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/proot_binary.dart';
import 'package:otter_runtime/services/shared_folders.dart';
import 'package:otter_runtime/services/unavailable_runtime.dart';
import 'package:otter_runtime/view_models/runtime_view_model.dart';

/// A browser runs no commands.
LinuxRuntime loadRuntime({
  required Future<String> Function() home,
  LinuxSetup? linux,
  RuntimePreferences? preferences,
  HostFolders Function()? hostFolders,
  MicrophoneAccess? microphone,
  void Function(String message)? log,
}) => const UnavailableRuntime();
