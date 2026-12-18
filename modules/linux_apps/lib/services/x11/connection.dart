// The X11 wire protocol, as much of it as a window manager needs.
//
// Pure Dart: no Flutter, so it can move into a package of its own.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

/// What the X server said when the connection was set up.
class X11Setup {
  const X11Setup({
    required this.resourceIdBase,
    required this.resourceIdMask,
    required this.root,
    required this.rootVisual,
    required this.rootDepth,
    required this.width,
    required this.height,
    required this.vendor,
  });

  /// Ids this client may give its own windows and other resources.
  final int resourceIdBase, resourceIdMask;

  /// The first screen's root window and its visual.
  final int root, rootVisual, rootDepth;

  /// The first screen's size in pixels.
  final int width, height;

  final String vendor;
}

/// An error the X server sent for one of this client's requests.
class X11Error implements Exception {
  const X11Error(this.code, this.sequence, this.value, this.major, this.minor);

  /// The error's code, such as [X11ErrorCode.window].
  final int code;
  final int sequence, value, major, minor;

  @override
  String toString() =>
      'X11Error(code $code, request $major.$minor, value 0x${value.toRadixString(16)})';
}

/// Error codes of the core protocol.
abstract final class X11ErrorCode {
  static const request = 1,
      value = 2,
      window = 3,
      atom = 5,
      match = 8,
      access = 10,
      idChoice = 14;
}

/// A reply, or the event or error the server sent: 32 bytes or more,
/// read little-endian.
class X11Message {
  X11Message(this.bytes) : data = ByteData.sublistView(bytes);

  final Uint8List bytes;
  final ByteData data;

  int u8(int offset) => data.getUint8(offset);
  int u16(int offset) => data.getUint16(offset, Endian.little);
  int i16(int offset) => data.getInt16(offset, Endian.little);
  int u32(int offset) => data.getUint32(offset, Endian.little);
  int i32(int offset) => data.getInt32(offset, Endian.little);

  /// The event's code without the bit that marks a `SendEvent`.
  int get code => bytes[0] & 0x7f;

  /// Whether another client sent this event with `SendEvent`.
  bool get sent => bytes[0] & 0x80 != 0;
}

/// A connection to an X server, little-endian, without authorization.
///
/// Requests go out at once; those with a reply return a future that
/// completes with it, or with an [X11Error]. Errors for requests without a
/// reply, and every event, arrive on [errors] and [events].
class X11Connection {
  X11Connection._(this._write, this.setup);

  /// Sets up a connection over [input] and [write], such as a socket's.
  static Future<X11Connection> connect(
    Stream<List<int>> input,
    void Function(List<int> bytes) write,
  ) async {
    final reader = _Reader();
    final setupDone = Completer<X11Setup>();
    X11Connection? connection;
    late final StreamSubscription<List<int>> subscription;
    subscription = input.listen(
      (chunk) {
        reader.add(chunk);
        if (connection == null) {
          final setup = reader.takeSetup();
          if (setup == null) return;
          if (setup case final _SetupFailure failure) {
            setupDone.completeError(StateError(failure.reason));
            unawaited(subscription.cancel());
            return;
          }
          connection = X11Connection._(write, (setup as _SetupOk).setup)
            .._subscription = subscription;
          setupDone.complete(connection!.setup);
        }
        connection!._read(reader);
      },
      onError: (Object error) {
        if (!setupDone.isCompleted) setupDone.completeError(error);
        connection?._fail(error);
      },
      onDone: () {
        if (!setupDone.isCompleted) {
          setupDone.completeError(StateError('the X server closed'));
        }
        connection?._fail(StateError('the X server closed'));
      },
    );
    // Byte order, protocol 11.0, no authorization.
    write(Uint8List.fromList([0x6c, 0, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0]));
    await setupDone.future;
    return connection!;
  }

  final void Function(List<int> bytes) _write;
  final X11Setup setup;
  StreamSubscription<List<int>>? _subscription;
  final _events = StreamController<X11Message>.broadcast(sync: true);
  final _errors = StreamController<X11Error>.broadcast(sync: true);
  final _closed = Completer<void>();

  /// Events, in the order the server sent them.
  Stream<X11Message> get events => _events.stream;

  /// Errors for requests that have no reply.
  Stream<X11Error> get errors => _errors.stream;

  /// Completes when the server closes the connection.
  Future<void> get done => _closed.future;

  bool get isClosed => _closed.isCompleted;

  int _sequence = 0;
  int _nextId = 0;
  final _pending = <int, Completer<X11Message>>{};

  /// A resource id of this client's, for a window it creates.
  int newId() {
    final mask = setup.resourceIdMask;
    final step = mask & -mask;
    final id = setup.resourceIdBase | (_nextId * step & mask);
    _nextId++;
    return id;
  }

  /// Sends a request; [body] follows the 4-byte header and is padded.
  /// Returns its sequence number.
  int send(int opcode, int data, List<int> body) {
    final padded = (body.length + 3) & ~3;
    final message = Uint8List(4 + padded)
      ..[0] = opcode
      ..[1] = data
      ..setRange(4, 4 + body.length, body);
    ByteData.sublistView(message)
        .setUint16(2, message.length ~/ 4, Endian.little);
    if (!isClosed) _write(message);
    return _sequence = (_sequence + 1) & 0xffff;
  }

  /// Sends a request that has a reply, and waits for it.
  Future<X11Message> call(int opcode, int data, List<int> body) {
    final sequence = send(opcode, data, body);
    if (isClosed) return Future.error(StateError('the X server closed'));
    return (_pending[sequence] = Completer<X11Message>()).future;
  }

  void _read(_Reader reader) {
    while (true) {
      final message = reader.takeMessage();
      if (message == null) return;
      final sequence = message.u16(2);
      switch (message.bytes[0]) {
        case 0:
          final error = X11Error(
            message.u8(1),
            sequence,
            message.u32(4),
            message.u8(10),
            message.u16(8),
          );
          if (_pending.remove(sequence) case final waiting?) {
            waiting.completeError(error);
          } else {
            _errors.add(error);
          }
        case 1:
          _pending.remove(sequence)?.complete(message);
        default:
          _events.add(message);
      }
    }
  }

  void _fail(Object error) {
    if (_closed.isCompleted) return;
    _closed.complete();
    for (final waiting in _pending.values) {
      waiting.completeError(error);
    }
    _pending.clear();
    unawaited(_events.close());
    unawaited(_errors.close());
  }

  /// Stops reading; the caller closes the socket.
  Future<void> close() async {
    _fail(StateError('closed'));
    await _subscription?.cancel();
  }
}

sealed class _SetupResult {}

class _SetupOk extends _SetupResult {
  _SetupOk(this.setup);
  final X11Setup setup;
}

class _SetupFailure extends _SetupResult {
  _SetupFailure(this.reason);
  final String reason;
}

/// Bytes from the server, cut into messages.
class _Reader {
  final _buffer = BytesBuilder(copy: false);
  Uint8List _bytes = Uint8List(0);
  int _start = 0;

  void add(List<int> chunk) {
    if (_start < _bytes.length) {
      _buffer.add(Uint8List.sublistView(_bytes, _start));
    }
    _buffer.add(chunk is Uint8List ? chunk : Uint8List.fromList(chunk));
    _bytes = _buffer.takeBytes();
    _start = 0;
  }

  int get _available => _bytes.length - _start;

  Uint8List? _take(int length) {
    if (_available < length) return null;
    final taken = Uint8List.fromList(
      Uint8List.sublistView(_bytes, _start, _start + length),
    );
    _start += length;
    return taken;
  }

  int _u16(int offset) =>
      ByteData.sublistView(_bytes).getUint16(_start + offset, Endian.little);

  int _u32(int offset) =>
      ByteData.sublistView(_bytes).getUint32(_start + offset, Endian.little);

  _SetupResult? takeSetup() {
    if (_available < 8) return null;
    final length = 8 + _u16(6) * 4;
    final status = _bytes[_start];
    final reasonLength = _bytes[_start + 1];
    final bytes = _take(length);
    if (bytes == null) return null;
    if (status != 1) {
      final reason = status == 0
          ? latin1.decode(bytes.sublist(8, 8 + reasonLength))
          : 'the X server asks for authorization';
      return _SetupFailure(reason);
    }
    final m = X11Message(bytes);
    final vendorLength = m.u16(24);
    final screens = m.u8(28);
    final formats = m.u8(29);
    if (screens == 0) return _SetupFailure('the X server has no screen');
    final vendorEnd = 40 + vendorLength;
    final screen = ((vendorEnd + 3) & ~3) + formats * 8;
    return _SetupOk(
      X11Setup(
        resourceIdBase: m.u32(12),
        resourceIdMask: m.u32(16),
        vendor: latin1.decode(bytes.sublist(40, vendorEnd)),
        root: m.u32(screen),
        width: m.u16(screen + 20),
        height: m.u16(screen + 22),
        rootVisual: m.u32(screen + 32),
        rootDepth: m.u8(screen + 38),
      ),
    );
  }

  X11Message? takeMessage() {
    if (_available < 32) return null;
    // A reply, and a generic event, may be longer than 32 bytes.
    final kind = _bytes[_start] & 0x7f;
    final extra = kind == 1 || kind == 35 ? _u32(4) * 4 : 0;
    final bytes = _take(32 + extra);
    return bytes == null ? null : X11Message(bytes);
  }
}
