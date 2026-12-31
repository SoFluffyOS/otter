import 'dart:async';
import 'dart:io';

import 'package:otter_linux_apps/services/linux_programs.dart';

/// Implemented by the app runner: plays sound on the device.
abstract interface class SoundOutput {
  /// Makes a pipe at [path] and plays what arrives in it from now on, as
  /// stereo in 16 bits at [SoundHost.rate].
  Future<void> open(String path);

  Future<void> close();
}

/// Runs PulseAudio in Debian, so programs there can play sound. It mixes
/// what they play into one pipe, which [output] plays.
class SoundHost {
  SoundHost({
    required this.root,
    required this.runtimeFolder,
    required this.start,
    required this.output,
    this.log,
    this.settled = const Duration(seconds: 30),
  });

  /// The Linux root folder on the device.
  final String root;

  /// The device's folder that is [_guestFolder] in Debian.
  final String runtimeFolder;

  /// Starts a command in Debian.
  final StartProgram start;

  final SoundOutput output;
  final void Function(String message)? log;

  /// PulseAudio that ran this long and ended had a crash, and starts again.
  /// One that ends sooner can't run here.
  final Duration settled;

  static const rate = 48000;
  static const _guestFolder = '/run/user/0';
  static const _pipe = 'otter-sound';

  /// The command that runs it: with nothing but the socket programs look
  /// for and the pipe. When nothing has played for two seconds, it sends
  /// nothing, so neither side keeps the phone awake. PRoot has no memory to
  /// share with it by name.
  static const command =
      'mkdir -p $_guestFolder/pulse && rm -f $_guestFolder/pulse/native && '
      'exec pulseaudio -n --daemonize=no --use-pid-file=no '
      '--exit-idle-time=-1 --disable-shm=yes '
      '--log-target=stderr --log-level=error '
      '-L "module-native-protocol-unix auth-anonymous=1 '
      'socket=$_guestFolder/pulse/native" '
      '-L "module-pipe-sink file=$_guestFolder/$_pipe sink_name=otter '
      'sink_properties=device.description=Otter '
      'format=s16le rate=$rate channels=2" '
      '-L "module-suspend-on-idle timeout=2"';

  bool _running = false;
  bool _disposed = false;

  /// Whether Debian has PulseAudio.
  bool get installed => File('$root/usr/bin/pulseaudio').existsSync();

  /// Starts PulseAudio if Debian has it and it isn't running.
  void check() {
    if (_running || _disposed || !installed) return;
    unawaited(_run());
  }

  Future<void> _run() async {
    _running = true;
    final time = Stopwatch()..start();
    try {
      await output.open('$runtimeFolder/$_pipe');
      final code = await start(command);
      log?.call('sound: PulseAudio ended with $code');
    } on Object catch (error) {
      log?.call('sound: $error');
      time.reset();
    }
    _running = false;
    if (time.elapsed >= settled) {
      check();
    } else if (!_disposed) {
      await output.close();
    }
  }

  /// Plays nothing any more. PulseAudio ends with Otter.
  Future<void> dispose() async {
    _disposed = true;
    await output.close();
  }
}
