import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:otter_pictures/src/picture_textures.dart';

PictureTextures? platformTextures() =>
    Platform.isAndroid ? _NativeTextures() : null;

/// `pictures.c`.
final _library = DynamicLibrary.open('libotter_pictures.so');
final _hold = _library.lookupFunction<Int Function(Int), int Function(int)>(
  'otter_pictures_hold',
);

class _NativeTextures implements PictureTextures {
  _NativeTextures() {
    _channel.setMethodCallHandler(_told);
  }

  static const _channel = MethodChannel('otter_pictures');
  final _worker = _Worker();
  final _textures = <int, _NativeTexture>{};

  @override
  SharedPixels? open(int descriptor) {
    final own = _hold(descriptor);
    return own < 0 ? null : _NativePixels(_worker, own);
  }

  @override
  Future<PictureTexture?> create(
    int width,
    int height, {
    bool solid = true,
  }) async {
    try {
      final made = await _channel.invokeMapMethod<String, int>('create', {
        'width': width,
        'height': height,
      });
      final id = made!['id']!;
      return _textures[id] = _NativeTexture(
        this,
        id,
        width,
        height,
        solid,
        made['window']!,
      );
    } on PlatformException {
      return null;
    }
  }

  /// Android took a texture's surface away, or gave it a new one.
  Future<void> _told(MethodCall call) async {
    final id = call.arguments['id'] as int;
    final window = call.arguments['window'] as int;
    final texture = _textures[id];
    if (texture == null) {
      // It was let go of meanwhile.
      if (window != 0) _worker.release(window);
      return;
    }
    texture._onto(window);
  }
}

class _NativePixels implements SharedPixels {
  _NativePixels(this._worker, this._descriptor);

  final _Worker _worker;
  final int _descriptor;
  bool _closed = false;

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _worker.close(_descriptor);
  }
}

class _NativeTexture implements PictureTexture {
  _NativeTexture(
    this._owner,
    this.id,
    this.width,
    this.height,
    this.solid,
    this._window,
  );

  final _NativeTextures _owner;

  @override
  final int id;
  @override
  final int width;
  @override
  final int height;
  @override
  final bool solid;
  @override
  void Function()? onEmptied;

  /// The `ANativeWindow` to draw on, or 0 while Android has none for it.
  int _window;
  bool _disposed = false;

  void _onto(int window) {
    if (_window != 0) _owner._worker.release(_window);
    _window = window;
    if (window != 0) onEmptied?.call();
  }

  @override
  Future<bool> show(
    SharedPixels pixels, {
    required int offset,
    required int stride,
    required int top,
    required int bottom,
  }) async {
    final from = pixels as _NativePixels;
    if (_disposed || from._closed) return false;
    // [onEmptied] asks for all of it later.
    if (_window == 0) return true;
    final window = _window;
    final shown = await _owner._worker.show((
      window: window,
      descriptor: from._descriptor,
      offset: offset,
      stride: stride,
      width: width,
      height: height,
      top: top,
      bottom: bottom,
      solid: solid ? 1 : 0,
    ));
    // It may have failed because the surface went away.
    return shown || window != _window;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    onEmptied = null;
    _owner._textures.remove(id);
    if (_window != 0) _owner._worker.release(_window);
    _window = 0;
    unawaited(_NativeTextures._channel.invokeMethod('release', {'id': id}));
  }
}

typedef _Show = ({
  int window,
  int descriptor,
  int offset,
  int stride,
  int width,
  int height,
  int top,
  int bottom,
  int solid,
});
typedef _Release = ({int window});
typedef _Close = ({int descriptor});

/// An isolate that does one thing after the other, so that copying pictures
/// never holds up Otter's own.
class _Worker {
  Future<SendPort>? _starting;
  final _answers = <Completer<bool>>[];

  Future<SendPort> _start() async {
    final port = ReceivePort();
    final started = Completer<SendPort>();
    port.listen((message) {
      if (message is SendPort) {
        started.complete(message);
      } else {
        // It answers in the order it was asked.
        _answers.removeAt(0).complete(message as bool);
      }
    });
    await Isolate.spawn(_work, port.sendPort, debugName: 'pictures');
    return started.future;
  }

  void _send(Object message) =>
      unawaited((_starting ??= _start()).then((port) => port.send(message)));

  Future<bool> show(_Show picture) {
    final answer = Completer<bool>();
    _answers.add(answer);
    _send(picture);
    return answer.future;
  }

  void release(int window) => _send((window: window));
  void close(int descriptor) => _send((descriptor: descriptor));

  static void _work(SendPort main) {
    final show = _library
        .lookupFunction<
          Int Function(IntPtr, Int, Int64, Int, Int, Int, Int, Int, Int),
          int Function(int, int, int, int, int, int, int, int, int)
        >('otter_pictures_show');
    final release = _library
        .lookupFunction<Void Function(IntPtr), void Function(int)>(
          'otter_pictures_release',
        );
    final close = _library
        .lookupFunction<Void Function(Int), void Function(int)>(
          'otter_pictures_close',
        );
    final port = ReceivePort();
    main.send(port.sendPort);
    port.listen((message) {
      switch (message) {
        case final _Show p:
          main.send(
            show(
                  p.window,
                  p.descriptor,
                  p.offset,
                  p.stride,
                  p.width,
                  p.height,
                  p.top,
                  p.bottom,
                  p.solid,
                ) ==
                0,
          );
        case final _Release gone:
          release(gone.window);
        case final _Close gone:
          close(gone.descriptor);
      }
    });
  }
}
