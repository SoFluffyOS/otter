import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/native_tools_runtime.dart';

/// The device's own tools, starting in the folder [home] finds.
LinuxRuntime loadRuntime({required Future<String> Function() home}) =>
    NativeToolsRuntime(locateHome: home);
