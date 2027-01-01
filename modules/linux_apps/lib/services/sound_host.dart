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

/// Implemented by the app runner: hears the device's microphone.
abstract interface class SoundInput {
  /// Writes what the microphone hears into the pipe at [path] from now on,
  /// while something reads it, as one channel in 16 bits at
  /// [SoundHost.rate].
  Future<void> open(String path);

  Future<void> close();
}

/// Runs PulseAudio in Debian, so programs there can play sound. It mixes
/// what they play into one pipe, which [output] plays. With [microphone] on
/// they can record too, what [input] hears.
class SoundHost {
  SoundHost({
    required this.root,
    required this.runtimeFolder,
    required this.start,
    required this.output,
    this.input,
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
  final SoundInput? input;
  final void Function(String message)? log;

  /// PulseAudio that ran this long and ended had a crash, and starts again.
  /// One that ends sooner can't run here.
  final Duration settled;

  static const rate = 48000;
  static const _guestFolder = '/run/user/0';
  static const _pipe = 'otter-sound';
  static const _microphonePipe = 'otter-microphone';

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

  /// Gives PulseAudio a microphone. It makes the pipe itself, and reads it
  /// only while a program records. It may have just started, and not listen
  /// yet.
  static const connectCommand =
      'for i in 1 2 3 4 5 6 7 8 9 10; do '
      'rm -f $_guestFolder/$_microphonePipe; '
      'pactl load-module module-pipe-source '
      'file=$_guestFolder/$_microphonePipe source_name=microphone '
      'source_properties=device.description=Microphone '
      'format=s16le rate=$rate channels=1 && exit 0; '
      'sleep 1; done; exit 1';

  /// Takes the microphone away again, so programs see none.
  static const disconnectCommand = 'pactl unload-module module-pipe-source';

  bool _running = false;
  int _runs = 0;
  bool _settling = false;
  bool _connected = false;
  bool _disposed = false;

  /// Whether Debian has PulseAudio.
  bool get installed => File('$root/usr/bin/pulseaudio').existsSync();

  /// Starts PulseAudio if Debian has it and it isn't running.
  void check() {
    if (_running || _disposed || !installed) return;
    unawaited(_run());
  }

  /// Whether programs have a microphone.
  bool get microphone => _microphone;
  bool _microphone = false;
  set microphone(bool value) {
    if (_microphone == value) return;
    _microphone = value;
    unawaited(_settle());
  }

  /// Brings PulseAudio to what [microphone] says, one step after another.
  Future<void> _settle() async {
    final input = this.input;
    if (input == null || _settling) return;
    _settling = true;
    try {
      while (_running && !_disposed && _connected != _microphone) {
        final run = _runs;
        if (_connected) {
          // First, so nothing is heard from here on.
          await input.close();
          _connected = false;
          await start(disconnectCommand);
          continue;
        }
        final code = await start(connectCommand);
        if (run != _runs) continue;
        if (code != 0) {
          log?.call('sound: no microphone, $code');
          break;
        }
        _connected = true;
        if (_microphone && !_disposed) {
          await input.open('$runtimeFolder/$_microphonePipe');
        }
      }
    } on Object catch (error) {
      log?.call('sound: $error');
    } finally {
      _settling = false;
    }
  }

  Future<void> _run() async {
    _running = true;
    _runs += 1;
    final time = Stopwatch()..start();
    try {
      await output.open('$runtimeFolder/$_pipe');
      final ended = start(command);
      unawaited(_settle());
      final code = await ended;
      log?.call('sound: PulseAudio ended with $code');
    } on Object catch (error) {
      log?.call('sound: $error');
      time.reset();
    }
    _running = false;
    if (_connected) {
      _connected = false;
      await input?.close();
    }
    if (time.elapsed >= settled) {
      check();
    } else if (!_disposed) {
      await output.close();
    }
  }

  /// Plays and hears nothing any more. PulseAudio ends with Otter.
  Future<void> dispose() async {
    _disposed = true;
    await input?.close();
    await output.close();
  }
}
