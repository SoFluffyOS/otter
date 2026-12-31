// The core requests, and the Composite extension's, that a window manager
// sends, and the events it reads.
import 'dart:convert';
import 'dart:typed_data';

import 'connection.dart';

/// Event codes of the core protocol.
abstract final class X11Event {
  static const keyPress = 2,
      focusIn = 9,
      focusOut = 10,
      createNotify = 16,
      destroyNotify = 17,
      unmapNotify = 18,
      mapNotify = 19,
      mapRequest = 20,
      reparentNotify = 21,
      configureNotify = 22,
      configureRequest = 23,
      propertyNotify = 28,
      selectionClear = 29,
      selectionRequest = 30,
      selectionNotify = 31,
      clientMessage = 33;
}

/// Bits of a window's event mask.
abstract final class X11EventMask {
  static const keyPress = 1 << 0,
      enterWindow = 1 << 4,
      leaveWindow = 1 << 5,
      exposure = 1 << 15,
      structureNotify = 1 << 17,
      substructureNotify = 1 << 19,
      substructureRedirect = 1 << 20,
      focusChange = 1 << 21,
      propertyChange = 1 << 22;
}

/// Bits of `ConfigureWindow`'s value mask.
abstract final class X11Configure {
  static const x = 1, y = 2, width = 4, height = 8, border = 16, stack = 64;

  /// Stack modes.
  static const above = 0, below = 1;
}

/// Predefined atoms.
abstract final class X11Atom {
  static const none = 0,
      atom = 4,
      cardinal = 6,
      resourceManager = 23,
      string = 31,
      window = 33,
      wmClass = 67,
      wmHints = 35,
      wmName = 39,
      wmNormalHints = 40,
      wmSizeHints = 41,
      wmTransientFor = 68;
}

/// A property's value, from `GetProperty`.
class X11Property {
  const X11Property(this.type, this.format, this.bytes);

  /// The property's type atom; [X11Atom.none] when it isn't set.
  final int type;

  /// 8, 16 or 32 bits an item; 0 when it isn't set.
  final int format;
  final Uint8List bytes;

  bool get isSet => type != X11Atom.none;

  /// The value as 32-bit items.
  List<int> get cards {
    if (format != 32) return const [];
    final data = ByteData.sublistView(bytes);
    return [
      for (var i = 0; i + 4 <= bytes.length; i += 4)
        data.getUint32(i, Endian.little),
    ];
  }

  /// The value as text: UTF-8 when [utf8Type] says so, else Latin-1.
  String text({int? utf8Type}) {
    if (format != 8) return '';
    return type == utf8Type
        ? utf8.decode(bytes, allowMalformed: true)
        : latin1.decode(bytes);
  }

  /// The value as Latin-1 strings ending in NUL, as `WM_CLASS` holds.
  List<String> get strings {
    if (format != 8) return const [];
    final text = latin1.decode(bytes);
    final parts = text.split('\u0000');
    if (parts.isNotEmpty && parts.last.isEmpty) parts.removeLast();
    return parts;
  }
}

/// The parts of an extension the server gave it.
typedef X11Extension = ({int major, int firstEvent, int firstError});

Uint8List _cards(List<int> values) {
  final data = ByteData(values.length * 4);
  for (var i = 0; i < values.length; i++) {
    data.setUint32(i * 4, values[i] & 0xffffffff, Endian.little);
  }
  return data.buffer.asUint8List();
}

Uint8List _pad(List<int> bytes) =>
    Uint8List((bytes.length + 3) & ~3)..setRange(0, bytes.length, bytes);

/// The requests a window manager sends.
extension X11Requests on X11Connection {
  /// `CreateWindow`: an input-only window of [parent]'s, for the window
  /// manager's own use.
  void createWindow(
    int window,
    int parent, {
    int x = 0,
    int y = 0,
    int width = 1,
    int height = 1,
    bool inputOnly = true,
    int eventMask = 0,
  }) {
    final mask = eventMask == 0 ? 0 : 0x800;
    final header = ByteData(28)
      ..setUint32(0, window, Endian.little)
      ..setUint32(4, parent, Endian.little)
      ..setInt16(8, x, Endian.little)
      ..setInt16(10, y, Endian.little)
      ..setUint16(12, width, Endian.little)
      ..setUint16(14, height, Endian.little)
      ..setUint16(16, 0, Endian.little)
      ..setUint16(18, inputOnly ? 2 : 1, Endian.little)
      ..setUint32(20, 0, Endian.little)
      ..setUint32(24, mask, Endian.little);
    send(1, 0, [
      ...header.buffer.asUint8List(),
      if (mask != 0) ..._cards([eventMask]),
    ]);
  }

  /// `ChangeWindowAttributes` with only an event mask.
  void selectInput(int window, int eventMask) =>
      send(2, 0, _cards([window, 0x800, eventMask]));

  /// `GetWindowAttributes`: whether [window] is override-redirect, and
  /// mapped.
  Future<({bool overrideRedirect, bool mapped})> windowAttributes(
    int window,
  ) async {
    final reply = await call(3, 0, _cards([window]));
    return (overrideRedirect: reply.u8(27) != 0, mapped: reply.u8(26) == 2);
  }

  /// `DestroyWindow`.
  void destroyWindow(int window) => send(4, 0, _cards([window]));

  /// `MapWindow`.
  void mapWindow(int window) => send(8, 0, _cards([window]));

  /// `UnmapWindow`.
  void unmapWindow(int window) => send(10, 0, _cards([window]));

  /// `ConfigureWindow`, with only the values given.
  void configureWindow(
    int window, {
    int? x,
    int? y,
    int? width,
    int? height,
    int? border,
    int? stackMode,
  }) {
    var mask = 0;
    final values = <int>[];
    void add(int bit, int? value) {
      if (value == null) return;
      mask |= bit;
      values.add(value);
    }

    add(X11Configure.x, x);
    add(X11Configure.y, y);
    add(X11Configure.width, width);
    add(X11Configure.height, height);
    add(X11Configure.border, border);
    add(X11Configure.stack, stackMode);
    if (mask == 0) return;
    final head = ByteData(8)
      ..setUint32(0, window, Endian.little)
      ..setUint16(4, mask, Endian.little);
    send(12, 0, [...head.buffer.asUint8List(), ..._cards(values)]);
  }

  /// `QueryTree`: [window]'s children, bottom first.
  Future<List<int>> children(int window) async {
    final reply = await call(15, 0, _cards([window]));
    final count = reply.u16(16);
    return [for (var i = 0; i < count; i++) reply.u32(32 + i * 4)];
  }

  /// `InternAtom`.
  Future<int> internAtom(String name, {bool onlyIfExists = false}) async {
    final bytes = latin1.encode(name);
    final head = ByteData(4)..setUint16(0, bytes.length, Endian.little);
    final reply = await call(16, onlyIfExists ? 1 : 0, [
      ...head.buffer.asUint8List(),
      ..._pad(bytes),
    ]);
    return reply.u32(8);
  }

  /// `GetAtomName`.
  Future<String> atomName(int atom) async {
    final reply = await call(17, 0, _cards([atom]));
    return latin1.decode(reply.bytes.sublist(32, 32 + reply.u16(8)));
  }

  /// `ChangeProperty`, replacing [property]'s value with 32-bit [values].
  void setCards(int window, int property, int type, List<int> values) =>
      _changeProperty(
        window,
        property,
        type,
        32,
        values.length,
        _cards(values),
      );

  /// `ChangeProperty`, replacing [property]'s value with [bytes], such as
  /// text.
  void setText(int window, int property, int type, List<int> bytes) =>
      _changeProperty(window, property, type, 8, bytes.length, _pad(bytes));

  void _changeProperty(
    int window,
    int property,
    int type,
    int format,
    int length,
    List<int> data,
  ) {
    final head = ByteData(20)
      ..setUint32(0, window, Endian.little)
      ..setUint32(4, property, Endian.little)
      ..setUint32(8, type, Endian.little)
      ..setUint8(12, format)
      ..setUint32(16, length, Endian.little);
    send(
      18,
      0,
      Uint8List(20 + data.length)
        ..setRange(0, 20, head.buffer.asUint8List())
        ..setRange(20, 20 + data.length, data),
    );
  }

  /// `DeleteProperty`.
  void deleteProperty(int window, int property) =>
      send(19, 0, _cards([window, property]));

  /// `GetProperty`, of any type, up to [longs] 32-bit units; with
  /// [delete], the property goes once read.
  Future<X11Property> property(
    int window,
    int property, {
    int longs = 8192,
    bool delete = false,
  }) async {
    final reply = await call(
      20,
      delete ? 1 : 0,
      _cards([window, property, X11Atom.none, 0, longs]),
    );
    final format = reply.u8(1);
    final items = reply.u32(16);
    final size = items * (format ~/ 8);
    return X11Property(
      reply.u32(8),
      format,
      Uint8List.fromList(reply.bytes.sublist(32, 32 + size)),
    );
  }

  /// `SetSelectionOwner`.
  void setSelectionOwner(int owner, int selection, {int time = 0}) =>
      send(22, 0, _cards([owner, selection, time]));

  /// `ConvertSelection`: asks [selection]'s owner for it as [target], put
  /// in [requestor]'s [property].
  void convertSelection(
    int requestor,
    int selection,
    int target,
    int property, {
    int time = 0,
  }) => send(24, 0, _cards([requestor, selection, target, property, time]));

  /// Tells [requestor] its `ConvertSelection` was answered in [property],
  /// or refused with none.
  void selectionNotify(
    int requestor,
    int selection,
    int target,
    int property, {
    int time = 0,
  }) {
    final event = ByteData(32)
      ..setUint8(0, X11Event.selectionNotify)
      ..setUint32(4, time, Endian.little)
      ..setUint32(8, requestor, Endian.little)
      ..setUint32(12, selection, Endian.little)
      ..setUint32(16, target, Endian.little)
      ..setUint32(20, property, Endian.little);
    sendEvent(requestor, event.buffer.asUint8List());
  }

  /// Tells [window]'s program where its window is, by a synthetic
  /// `ConfigureNotify`, as a window manager does when it doesn't grant a
  /// `ConfigureWindow`.
  void configureNotify(
    int window, {
    required int x,
    required int y,
    required int width,
    required int height,
  }) {
    final event = ByteData(32)
      ..setUint8(0, X11Event.configureNotify)
      ..setUint32(4, window, Endian.little)
      ..setUint32(8, window, Endian.little)
      ..setInt16(16, x, Endian.little)
      ..setInt16(18, y, Endian.little)
      ..setUint16(20, width, Endian.little)
      ..setUint16(22, height, Endian.little);
    sendEvent(
      window,
      event.buffer.asUint8List(),
      eventMask: X11EventMask.structureNotify,
    );
  }

  /// `SendEvent` of a 32-byte [event] to [window].
  void sendEvent(
    int window,
    List<int> event, {
    int eventMask = 0,
    bool propagate = false,
  }) => send(25, propagate ? 1 : 0, [
    ..._cards([window, eventMask]),
    ...event,
  ]);

  /// A `ClientMessage` of [type] with five 32-bit [data] items, sent to
  /// [window].
  void sendClientMessage(int window, int type, List<int> data) {
    final event = ByteData(32)
      ..setUint8(0, X11Event.clientMessage)
      ..setUint8(1, 32)
      ..setUint32(4, window, Endian.little)
      ..setUint32(8, type, Endian.little);
    for (var i = 0; i < 5 && i < data.length; i++) {
      event.setUint32(12 + i * 4, data[i] & 0xffffffff, Endian.little);
    }
    sendEvent(window, event.buffer.asUint8List());
  }

  /// `SetInputFocus`, reverting to the root's pointer window.
  void setInputFocus(int window, {int time = 0}) =>
      send(42, 1, _cards([window, time]));

  /// `QueryExtension`; null when the server doesn't have it.
  Future<X11Extension?> queryExtension(String name) async {
    final bytes = latin1.encode(name);
    final head = ByteData(4)..setUint16(0, bytes.length, Endian.little);
    final reply = await call(98, 0, [
      ...head.buffer.asUint8List(),
      ..._pad(bytes),
    ]);
    if (reply.u8(8) == 0) return null;
    return (
      major: reply.u8(9),
      firstEvent: reply.u8(10),
      firstError: reply.u8(11),
    );
  }

  /// XFixes' `QueryVersion`, which servers want before other requests.
  Future<void> xfixesVersion(int major) => call(major, 0, _cards([5, 0]));

  /// XFixes' `SelectSelectionInput`: [window] hears when [selection]
  /// changes owner, or its owner goes away.
  void selectSelectionInput(int major, int window, int selection) =>
      send(major, 2, _cards([window, selection, 1 | 2 | 4]));

  /// `KillClient`: ends the program that made [resource].
  void killClient(int resource) => send(113, 0, _cards([resource]));

  /// Composite's `QueryVersion`, which servers want before other requests.
  Future<void> compositeVersion(int major) => call(major, 0, _cards([0, 4]));

  /// Composite's `RedirectSubwindows`, by hand: [window]'s children are
  /// drawn off screen, each into a picture of its own.
  void redirectSubwindows(int major, int window) => send(major, 2, [
    ..._cards([window]),
    1,
    0,
    0,
    0,
  ]);
}
