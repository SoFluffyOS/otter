part of 'compositor.dart';

/// The device's clipboard, which Linux programs share: text copied in one
/// pastes in the other.
abstract interface class SharedClipboard {
  /// The text on the clipboard, or null when there's none.
  Future<String?> readText();

  /// Puts [text] on the clipboard.
  Future<void> writeText(String text);
}

/// Text types programs offer and ask for, most precise first.
const _textTypes = [
  'text/plain;charset=utf-8',
  'UTF8_STRING',
  'text/plain',
  'TEXT',
  'STRING',
];

/// The most a program may copy as text, in bytes.
const _textLimit = 16 << 20;

/// What Linux programs paste: a program's own data, while it offers no text,
/// or else the device's clipboard.
class _Selection {
  _Selection(this.compositor);
  final LinuxCompositor compositor;

  /// Each program's data devices.
  final _devices = <Client, List<WlDataDevice>>{};

  /// A program's copy that isn't text, such as a picture, which only other
  /// Linux programs can paste; null while the device's clipboard is what's
  /// pasted.
  _Source? _program;

  /// Counts copies, so text read late doesn't overwrite a newer copy.
  int _copies = 0;

  /// The program last given the selection, and at which copy.
  Client? _offeredTo;
  int _offeredAt = -1;

  List<String> get _types => _program?.types ?? _textTypes;

  /// Tells [client], now that it has the keyboard, what it can paste.
  void focus(Client? client) {
    if (client == null) return;
    if (client == _offeredTo && _offeredAt == _copies) return;
    _offeredTo = client;
    _offeredAt = _copies;
    for (final device in _devices[client] ?? const <WlDataDevice>[]) {
      _offer(device);
    }
  }

  void _offer(WlDataDevice device) {
    final client = device.client;
    if (client.closed) return;
    final offer =
        client.create(WlDataOffer.iface.name, device.version) as WlDataOffer;
    offer.handler = _OfferHandler(this, _program);
    device.sendDataOffer(offer);
    for (final type in _types) {
      offer.sendOffer(type);
    }
    device.sendSelection(offer);
  }

  /// Tells the program with the keyboard again, after a copy.
  void _changed() {
    _copies++;
    _offeredTo = null;
    final surface = compositor._seat._keyboardOn;
    if (surface != null && !surface._resource.destroyed) {
      focus(surface._resource.client);
    }
  }

  void addDevice(WlDataDevice device) {
    final list = _devices.putIfAbsent(device.client, () => []);
    list.add(device);
    device.onDestroy(() => list.remove(device));
    if (compositor._seat._keyboardOn?._resource.client == device.client) {
      _offer(device);
    }
  }

  /// A program copied [source], or with null, nothing.
  void set(_Source? source) {
    final old = _program;
    if (old != null && old != source) {
      _program = null;
      old.cancel();
    }
    if (source == null) {
      if (old != null) _changed();
      return;
    }
    final text = _textTypes.where(source.types.contains).firstOrNull;
    final clipboard = compositor.clipboard;
    if (text == null || clipboard == null) {
      _program = source;
      _changed();
      return;
    }
    // Text goes on the device's clipboard, and is pasted from there.
    final copy = ++_copies;
    unawaited(_copyText(source, text, clipboard, copy));
  }

  Future<void> _copyText(
    _Source source,
    String type,
    SharedClipboard clipboard,
    int copy,
  ) async {
    final text = await source.read(type);
    if (copy != _copies) return;
    source.cancel();
    if (text != null) await clipboard.writeText(text);
    _changed();
  }

  /// An X program copied [text]: it goes on the device's clipboard, in
  /// place of any program's copy.
  Future<void> copiedText(String text) async {
    final clipboard = compositor.clipboard;
    if (clipboard == null) return;
    set(null);
    final copy = ++_copies;
    await clipboard.writeText(text);
    if (copy == _copies) _changed();
  }

  void forget(_Source source) {
    if (_program == source) {
      _program = null;
      _changed();
    }
  }
}

/// A program's `wl_data_source`: what it copied, in which types.
class _Source {
  _Source(this.resource);
  final WlDataSource resource;
  final types = <String>[];
  bool cancelled = false;

  /// Tells the program its copy was replaced, once.
  void cancel() {
    if (cancelled || resource.destroyed) return;
    cancelled = true;
    resource.sendCancelled();
  }

  /// Asks the program for its data as [type] and reads it as text; null
  /// when it sends none in time or too much.
  Future<String?> read(String type) async {
    if (resource.destroyed) return null;
    final (near, far) = await _socketPair();
    resource.sendSend(type, Fd.socket(far));
    final bytes = BytesBuilder(copy: false);
    final done = Completer<bool>();
    final subscription = near.listen(
      (event) {
        switch (event) {
          case RawSocketEvent.read:
            final chunk = near.read();
            if (chunk == null) return;
            bytes.add(chunk);
            if (bytes.length > _textLimit && !done.isCompleted) {
              done.complete(false);
            }
          case RawSocketEvent.readClosed:
          case RawSocketEvent.closed:
            if (!done.isCompleted) done.complete(true);
          case RawSocketEvent.write:
        }
      },
      onError: (Object _) {
        if (!done.isCompleted) done.complete(false);
      },
      onDone: () {
        if (!done.isCompleted) done.complete(true);
      },
    );
    final whole = await done.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () => false,
    );
    await subscription.cancel();
    await near.close();
    if (!whole) return null;
    return utf8.decode(bytes.takeBytes(), allowMalformed: true);
  }
}

/// Two connected Unix sockets: one end to send a program in place of a
/// pipe, the other to read what it writes.
Future<(RawSocket, RawSocket)> _socketPair() async {
  final dir = Directory.systemTemp.createTempSync('wl');
  try {
    final address = InternetAddress(
      '${dir.path}/s',
      type: InternetAddressType.unix,
    );
    final server = await RawServerSocket.bind(address, 0);
    final accepted = server.first;
    final near = await RawSocket.connect(address, 0);
    final far = await accepted;
    await server.close();
    return (near, far);
  } finally {
    dir.deleteSync(recursive: true);
  }
}

class _DataDeviceManagerHandler extends WlDataDeviceManagerHandler {
  _DataDeviceManagerHandler(this.selection);
  final _Selection selection;

  @override
  void createDataSource(WlDataDeviceManager resource, WlDataSource id) {
    final source = _Source(id);
    id
      ..handler = _DataSourceHandler(source)
      ..onDestroy(() => selection.forget(source));
  }

  @override
  void getDataDevice(
    WlDataDeviceManager resource,
    WlDataDevice id,
    WlSeat seat,
  ) {
    id.handler = _DataDeviceHandler(selection);
    selection.addDevice(id);
  }
}

class _DataSourceHandler extends WlDataSourceHandler {
  _DataSourceHandler(this.source);
  final _Source source;

  @override
  void offer(WlDataSource resource, String mimeType) {
    if (!source.types.contains(mimeType)) source.types.add(mimeType);
  }
}

class _DataDeviceHandler extends WlDataDeviceHandler {
  _DataDeviceHandler(this.selection);
  final _Selection selection;

  @override
  void setSelection(WlDataDevice resource, WlDataSource? source, int serial) {
    final handler = source?.handler;
    selection.set(handler is _DataSourceHandler ? handler.source : null);
  }
}

/// What a program can paste, with where it comes from: another program's
/// copy, or the device's clipboard when [source] is null.
class _OfferHandler extends WlDataOfferHandler {
  _OfferHandler(this.selection, this.source);
  final _Selection selection;
  final _Source? source;

  @override
  void receive(WlDataOffer resource, String mimeType, Fd fd) {
    final source = this.source;
    if (source != null) {
      if (source.cancelled || source.resource.destroyed) {
        fd.close();
      } else {
        // The connection closes Otter's copy once it's sent.
        source.resource.sendSend(mimeType, fd);
      }
      return;
    }
    unawaited(_paste(fd));
  }

  Future<void> _paste(Fd fd) async {
    try {
      final text = await selection.compositor.clipboard?.readText();
      if (text != null && text.isNotEmpty) {
        await fd.file.writeFrom(utf8.encode(text));
      }
    } on FileSystemException {
      // The program stopped reading.
    } finally {
      fd.close();
    }
  }
}
