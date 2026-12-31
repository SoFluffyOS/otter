import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

/// An X server in memory, with as much of the protocol as Otter's window
/// manager uses: atoms, properties, mapping and configuring windows. It
/// keeps no pixels and has no Composite extension.
class FakeXServer {
  static const root = 0x100;

  final _toClient = StreamController<List<int>>();

  /// What the client reads.
  Stream<List<int>> get output => _toClient.stream;

  /// Requests the client sent, as (opcode, data byte, body).
  final requests = <(int, int, ByteData)>[];

  final _atoms = <String, int>{
    'ATOM': 4,
    'CARDINAL': 6,
    'RESOURCE_MANAGER': 23,
    'STRING': 31,
    'WINDOW': 33,
    'WM_HINTS': 35,
    'WM_NAME': 39,
    'WM_NORMAL_HINTS': 40,
    'WM_SIZE_HINTS': 41,
    'WM_CLASS': 67,
    'WM_TRANSIENT_FOR': 68,
  };
  int _nextAtom = 100;

  /// Properties, by window and atom: type, format and bytes.
  final properties = <(int, int), (int, int, Uint8List)>{};

  /// Window geometry, by window.
  final geometry = <int, ({int x, int y, int width, int height})>{};

  /// Which windows are mapped.
  final mapped = <int>{};

  /// Windows the client asked to be killed.
  final killed = <int>[];

  /// Client messages the client sent: window and type.
  final sent = <(int, int, List<int>)>[];

  /// Every event the client sent, with the window it went to.
  final sentEvents = <(int, ByteData)>[];

  /// XFixes, which this server has: its major opcode and first event.
  static const xfixesMajor = 138, xfixesEvent = 87;

  /// Selection owners, by selection.
  final owners = <int, int>{};

  /// `ConvertSelection` requests: requestor, selection, target, property.
  final conversions = <(int, int, int, int)>[];

  int _sequence = 0;
  bool _setUp = false;
  final _pending = BytesBuilder();

  int atom(String name) => _atoms.putIfAbsent(name, () => _nextAtom++);

  /// Bytes from the client.
  void receive(List<int> bytes) {
    _pending.add(bytes);
    var data = _pending.takeBytes();
    var at = 0;
    if (!_setUp) {
      if (data.length < 12) {
        _pending.add(data);
        return;
      }
      _setUp = true;
      at = 12;
      _toClient.add(_setupReply());
    }
    while (data.length - at >= 4) {
      final view = ByteData.sublistView(data, at);
      final length = view.getUint16(2, Endian.little) * 4;
      if (data.length - at < length) break;
      final opcode = data[at], byte = data[at + 1];
      final body = ByteData.sublistView(data, at + 4, at + length);
      at += length;
      _sequence = (_sequence + 1) & 0xffff;
      requests.add((opcode, byte, body));
      _handle(opcode, byte, body);
    }
    if (at < data.length) _pending.add(Uint8List.sublistView(data, at));
    data = Uint8List(0);
  }

  int _u32(ByteData body, int offset) => body.getUint32(offset, Endian.little);

  void _handle(int opcode, int byte, ByteData body) {
    switch (opcode) {
      case 16: // InternAtom
        final length = body.getUint16(0, Endian.little);
        final name = latin1.decode(Uint8List.sublistView(body, 4, 4 + length));
        _reply(_cards(8, [atom(name)]));
      case 17: // GetAtomName
        final name = latin1.encode(
          _atoms.entries.firstWhere((e) => e.value == _u32(body, 0)).key,
        );
        final padded = (name.length + 3) & ~3;
        final reply = Uint8List(32 + padded)
          ..setRange(32, 32 + name.length, name);
        ByteData.sublistView(reply)
          ..setUint32(4, padded ~/ 4, Endian.little)
          ..setUint16(8, name.length, Endian.little);
        _reply(reply);
      case 98: // QueryExtension: XFixes only.
        final length = body.getUint16(0, Endian.little);
        final name = latin1.decode(Uint8List.sublistView(body, 4, 4 + length));
        final reply = Uint8List(32);
        if (name == 'XFIXES') {
          reply
            ..[8] = 1
            ..[9] = xfixesMajor
            ..[10] = xfixesEvent;
        }
        _reply(reply);
      case xfixesMajor when byte == 0: // XFixes QueryVersion
        _reply(_cards(8, [5, 0]));
      case 22: // SetSelectionOwner
        owners[_u32(body, 4)] = _u32(body, 0);
      case 24: // ConvertSelection
        conversions.add((
          _u32(body, 0),
          _u32(body, 4),
          _u32(body, 8),
          _u32(body, 12),
        ));
      case 18: // ChangeProperty
        final window = _u32(body, 0), property = _u32(body, 4);
        final type = _u32(body, 8), format = body.getUint8(12);
        final items = _u32(body, 16);
        final bytes = Uint8List.fromList(
          Uint8List.sublistView(body, 20, 20 + items * format ~/ 8),
        );
        properties[(window, property)] = (type, format, bytes);
      case 20: // GetProperty, deleting it when asked
        final key = (_u32(body, 0), _u32(body, 4));
        final value = byte == 1 ? properties.remove(key) : properties[key];
        if (value == null) {
          _reply(Uint8List(32));
        } else {
          final (type, format, bytes) = value;
          final padded = (bytes.length + 3) & ~3;
          final reply = Uint8List(32 + padded)
            ..[1] = format
            ..setRange(32, 32 + bytes.length, bytes);
          ByteData.sublistView(reply)
            ..setUint32(4, padded ~/ 4, Endian.little)
            ..setUint32(8, type, Endian.little)
            ..setUint32(16, bytes.length ~/ (format ~/ 8), Endian.little);
          _reply(reply);
        }
      case 8: // MapWindow
        final window = _u32(body, 0);
        if (mapped.add(window)) mapNotify(window);
      case 10: // UnmapWindow
        mapped.remove(_u32(body, 0));
      case 12: // ConfigureWindow
        final window = _u32(body, 0);
        final mask = body.getUint16(4, Endian.little);
        var now = geometry[window] ?? (x: 0, y: 0, width: 1, height: 1);
        var i = 8;
        int next() {
          final value = body.getInt32(i, Endian.little);
          i += 4;
          return value;
        }

        // Values come in the order of the mask's bits.
        final x = mask & 1 != 0 ? next() : now.x;
        final y = mask & 2 != 0 ? next() : now.y;
        final width = mask & 4 != 0 ? next() : now.width;
        final height = mask & 8 != 0 ? next() : now.height;
        now = (x: x, y: y, width: width, height: height);
        if (mask & 15 != 0) {
          geometry[window] = now;
          configureNotify(window);
        }
      case 25: // SendEvent of a client message
        final event = ByteData.sublistView(body, 8);
        sentEvents.add((_u32(body, 0), event));
        if (event.getUint8(0) != 33) return;
        sent.add((
          event.getUint32(4, Endian.little),
          event.getUint32(8, Endian.little),
          [
            for (var j = 0; j < 5; j++)
              event.getUint32(12 + j * 4, Endian.little),
          ],
        ));
      case 113: // KillClient
        killed.add(_u32(body, 0));
    }
  }

  Uint8List _cards(int at, List<int> values) {
    final reply = Uint8List(32);
    final view = ByteData.sublistView(reply);
    for (var i = 0; i < values.length; i++) {
      view.setUint32(at + i * 4, values[i], Endian.little);
    }
    return reply;
  }

  void _reply(Uint8List reply) {
    reply[0] = 1;
    ByteData.sublistView(reply).setUint16(2, _sequence, Endian.little);
    _toClient.add(reply);
  }

  Uint8List _setupReply() {
    const vendor = 'Fake';
    // 32 bytes of header after the first 8, the vendor, then one screen.
    final reply = Uint8List(8 + 32 + 4 + 40);
    final view = ByteData.sublistView(reply)
      ..setUint8(0, 1)
      ..setUint16(2, 11, Endian.little)
      ..setUint16(6, (reply.length - 8) ~/ 4, Endian.little)
      ..setUint32(12, 0x600000, Endian.little)
      ..setUint32(16, 0x1fffff, Endian.little)
      ..setUint16(24, vendor.length, Endian.little)
      ..setUint8(28, 1)
      ..setUint8(29, 0);
    reply.setRange(40, 44, latin1.encode(vendor));
    view
      ..setUint32(44, root, Endian.little)
      ..setUint16(64, 1280, Endian.little)
      ..setUint16(66, 800, Endian.little)
      ..setUint32(76, 0x21, Endian.little)
      ..setUint8(82, 24);
    return reply;
  }

  void _event(int code, void Function(ByteData event) fill) {
    final event = Uint8List(32)..[0] = code;
    final view = ByteData.sublistView(event)
      ..setUint16(2, _sequence, Endian.little);
    fill(view);
    _toClient.add(event);
  }

  /// A program made [window], at [x], [y], [width] × [height].
  void createNotify(
    int window, {
    int x = 0,
    int y = 0,
    int width = 200,
    int height = 100,
    bool overrideRedirect = false,
  }) {
    geometry[window] = (x: x, y: y, width: width, height: height);
    _event(16, (e) {
      e
        ..setUint32(4, root, Endian.little)
        ..setUint32(8, window, Endian.little)
        ..setInt16(12, x, Endian.little)
        ..setInt16(14, y, Endian.little)
        ..setUint16(16, width, Endian.little)
        ..setUint16(18, height, Endian.little)
        ..setUint8(22, overrideRedirect ? 1 : 0);
    });
  }

  /// A program asks to map [window].
  void mapRequest(int window) => _event(20, (e) {
    e
      ..setUint32(4, root, Endian.little)
      ..setUint32(8, window, Endian.little);
  });

  /// [window] mapped: an override-redirect window maps without asking.
  void mapNotify(int window, {bool overrideRedirect = false}) {
    mapped.add(window);
    _event(19, (e) {
      e
        ..setUint32(4, root, Endian.little)
        ..setUint32(8, window, Endian.little)
        ..setUint8(12, overrideRedirect ? 1 : 0);
    });
  }

  void unmapNotify(int window) {
    mapped.remove(window);
    _event(18, (e) {
      e
        ..setUint32(4, root, Endian.little)
        ..setUint32(8, window, Endian.little);
    });
  }

  void destroyNotify(int window) => _event(17, (e) {
    e
      ..setUint32(4, root, Endian.little)
      ..setUint32(8, window, Endian.little);
  });

  void configureNotify(int window, {bool overrideRedirect = false}) {
    final now = geometry[window]!;
    _event(22, (e) {
      e
        ..setUint32(4, root, Endian.little)
        ..setUint32(8, window, Endian.little)
        ..setInt16(16, now.x, Endian.little)
        ..setInt16(18, now.y, Endian.little)
        ..setUint16(20, now.width, Endian.little)
        ..setUint16(22, now.height, Endian.little)
        ..setUint8(26, overrideRedirect ? 1 : 0);
    });
  }

  /// Xwayland tells the window manager the serial of [window]'s surface.
  void surfaceSerial(int window, int serial) => clientMessage(
    window,
    atom('WL_SURFACE_SERIAL'),
    [serial & 0xffffffff, serial >> 32],
  );

  void clientMessage(int window, int type, List<int> data) => _event(33, (e) {
    e
      ..setUint8(1, 32)
      ..setUint32(4, window, Endian.little)
      ..setUint32(8, type, Endian.little);
    for (var i = 0; i < data.length; i++) {
      e.setUint32(12 + i * 4, data[i], Endian.little);
    }
  });

  /// Sets a text property, as a program does.
  void setText(
    int window,
    String property,
    String text, {
    String type = 'STRING',
  }) {
    final bytes = type == 'UTF8_STRING'
        ? utf8.encode(text)
        : latin1.encode(text);
    properties[(window, atom(property))] = (
      atom(type),
      8,
      Uint8List.fromList(bytes),
    );
  }

  /// Sets a property of 32-bit items.
  void setCards(int window, String property, String type, List<int> values) {
    final bytes = Uint8List(values.length * 4);
    final view = ByteData.sublistView(bytes);
    for (var i = 0; i < values.length; i++) {
      view.setUint32(i * 4, values[i], Endian.little);
    }
    properties[(window, atom(property))] = (atom(type), 32, bytes);
  }

  /// Sets a property to [bytes] of the type called [type].
  void setBytes(int window, String property, String type, List<int> bytes) =>
      properties[(window, atom(property))] = (
        atom(type),
        8,
        Uint8List.fromList(bytes),
      );

  /// [property] changed, or was [deleted].
  void propertyNotify(int window, String property, {bool deleted = false}) =>
      _event(28, (e) {
        e
          ..setUint32(4, window, Endian.little)
          ..setUint32(8, atom(property), Endian.little)
          ..setUint8(16, deleted ? 1 : 0);
      });

  /// A program asks for [window] to be [width] × [height].
  void configureRequest(
    int window, {
    required int width,
    required int height,
  }) => _event(23, (e) {
    e
      ..setUint32(4, root, Endian.little)
      ..setUint32(8, window, Endian.little)
      ..setUint16(20, width, Endian.little)
      ..setUint16(22, height, Endian.little)
      ..setUint16(26, 4 | 8, Endian.little);
  });

  /// [owner] took [selection], as XFixes tells [window].
  void selectionOwner(int window, int owner, String selection) =>
      _event(xfixesEvent, (e) {
        e
          ..setUint32(4, window, Endian.little)
          ..setUint32(8, owner, Endian.little)
          ..setUint32(12, atom(selection), Endian.little);
      });

  /// The selection's owner answered [requestor]'s `ConvertSelection`.
  void selectionNotify(
    int requestor,
    String selection,
    int target,
    int property,
  ) => _event(31, (e) {
    e
      ..setUint32(8, requestor, Endian.little)
      ..setUint32(12, atom(selection), Endian.little)
      ..setUint32(16, target, Endian.little)
      ..setUint32(20, property, Endian.little);
  });

  /// [requestor] asks the selection's owner for it as [target].
  void selectionRequest(
    int owner,
    int requestor,
    String selection,
    String target,
    String property,
  ) => _event(30, (e) {
    e
      ..setUint32(8, owner, Endian.little)
      ..setUint32(12, requestor, Endian.little)
      ..setUint32(16, atom(selection), Endian.little)
      ..setUint32(20, atom(target), Endian.little)
      ..setUint32(24, atom(property), Endian.little);
  });

  Future<void> close() => _toClient.close();
}
