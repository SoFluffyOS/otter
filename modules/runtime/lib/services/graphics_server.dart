import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:otter_runtime/services/process_run.dart';

/// Where the server that draws on the graphics chip stands. [failed] means
/// it can't on this device.
enum GraphicsState { off, starting, ready, failed }

/// What tells Mesa in Debian to draw through Otter's [GraphicsServer].
/// Without the server running, a program with this ends as it starts.
const graphicsEnvironment = ['GALLIUM_DRIVER=virpipe'];

/// Runs virglrenderer's server beside Debian, so programs there draw 3D
/// pictures on the device's graphics chip, which only Android's own drivers
/// can use. Mesa sends it what to draw through a socket in Debian's `/tmp`.
class GraphicsServer extends ChangeNotifier {
  GraphicsServer({
    required this.executable,
    required String root,
    this.log,
    this.settled = const Duration(seconds: 30),
    this.patience = const Duration(seconds: 10),
    ProcessStarter? start,
  }) : socketPath = '$root/tmp/.virgl_test',
       _start = start ?? startProcess;

  /// The server's program on the device.
  final String executable;

  /// Where Mesa looks for it, as the device sees that place.
  final String socketPath;

  final void Function(String message)? log;

  /// A server that ran this long and ended had a crash, and starts again.
  final Duration settled;

  /// How long the server has to start and draw its first picture.
  final Duration patience;

  final ProcessStarter _start;

  GraphicsState get state => _state;
  GraphicsState _state = GraphicsState.off;

  /// Whether what starts now can draw on the chip.
  bool get ready => _wanted && _state == GraphicsState.ready;

  bool _wanted = false;
  bool _disposed = false;
  Process? _process;

  /// Starts the server when [wanted]. When it no longer is, the server stays
  /// for the programs that draw with it, and only what starts from now on
  /// goes without.
  void setWanted(bool wanted) {
    if (_disposed || _wanted == wanted) return;
    _wanted = wanted;
    if (wanted && _process == null && _state != GraphicsState.starting) {
      unawaited(_run());
    } else {
      notifyListeners();
    }
  }

  Future<void> _run() async {
    final time = Stopwatch()..start();
    _set(GraphicsState.starting);
    var answered = false;
    try {
      // One left by an earlier run would look like a server.
      final stale = File(socketPath);
      if (FileSystemEntity.typeSync(socketPath, followLinks: false) !=
          FileSystemEntityType.notFound) {
        stale.deleteSync();
      }
      // Each program gets a process of its own, so one that crashes its
      // server takes no other along.
      final process = await _start(executable, [
        '--use-egl-surfaceless',
        '--use-gles',
        '--socket-path',
        socketPath,
      ]);
      if (_disposed) {
        process.kill();
        return;
      }
      _process = process;
      unawaited(process.stdout.drain<void>());
      unawaited(process.stderr.drain<void>());
      var ended = false;
      final exit = process.exitCode.whenComplete(() => ended = true);
      answered = await _answers(() => ended);
      if (answered) {
        _set(GraphicsState.ready);
      } else {
        process.kill();
      }
      final code = await exit;
      log?.call('graphics: the server ended with $code');
    } on Object catch (error) {
      log?.call('graphics: $error');
    }
    _process = null;
    if (_disposed) return;
    if (answered && _wanted && time.elapsed >= settled) return _run();
    _set(answered && !_wanted ? GraphicsState.off : GraphicsState.failed);
  }

  /// Whether the server can use the chip. It finds out only when a program
  /// asks for a context, so this asks for one, and for what the chip can do.
  Future<bool> _answers(bool Function() ended) async {
    final time = Stopwatch()..start();
    // A socket isn't a file to `File.existsSync`.
    while (FileSystemEntity.typeSync(socketPath, followLinks: false) ==
        FileSystemEntityType.notFound) {
      if (ended() || _disposed || time.elapsed > patience) return false;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    Socket? socket;
    try {
      socket = await Socket.connect(
        InternetAddress(socketPath, type: InternetAddressType.unix),
        0,
      );
      socket.add(question);
      final answer = await socket.first.timeout(patience);
      return answer.isNotEmpty;
    } on Object catch (error) {
      log?.call('graphics: no answer: $error');
      return false;
    } finally {
      socket?.destroy();
    }
  }

  /// Two messages, each with its length and its number first: make a
  /// context for a program named "otter", and say what the chip can do.
  @visibleForTesting
  static final Uint8List question = () {
    const makeContext = 8;
    const capabilities = 1;
    final name = [...'otter'.codeUnits, 0];
    final header = Uint32List.fromList([name.length, makeContext]);
    final ask = Uint32List.fromList([0, capabilities]);
    return Uint8List.fromList([
      ...header.buffer.asUint8List(),
      ...name,
      ...ask.buffer.asUint8List(),
    ]);
  }();

  void _set(GraphicsState state) {
    if (_disposed || _state == state) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _process?.kill();
    super.dispose();
  }
}
