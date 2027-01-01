part of 'compositor.dart';

/// The device's clipboard, which Linux programs share: text copied in one
/// pastes in the other.
abstract interface class SharedClipboard {
  /// The text on the clipboard, or null when there's none.
  Future<String?> readText();

  /// Puts [text] on the clipboard. A [secret] one, such as a password, is
  /// kept out of what shows or remembers what was copied, where the device
  /// can.
  Future<void> writeText(String text, {bool secret = false});

  /// What tells one copy on the clipboard from the next, or null when the
  /// clipboard is empty or the device doesn't say.
  Future<Object?> stamp();

  /// Whether the clipboard takes pictures, and can have them.
  bool get hasPictures;

  /// What the picture on the clipboard can be read as, such as `image/png`;
  /// empty when there's none.
  Future<List<String>> pictureTypes();

  /// The picture on the clipboard as [type], or null when there's none.
  Future<Uint8List?> readPicture(String type);

  /// Puts a picture on the clipboard: [bytes] of [type].
  Future<void> writePicture(Uint8List bytes, String type);
}

/// Text types programs offer and ask for, most precise first.
const _textTypes = [
  'text/plain;charset=utf-8',
  'UTF8_STRING',
  'text/plain',
  'TEXT',
  'STRING',
];

/// What password managers offer beside a password, so that clipboard
/// histories leave it out.
const _secretType = 'x-kde-passwordManagerHint';

/// Picture types the device's clipboard is given, best first.
const _pictureTypes = ['image/png', 'image/jpeg', 'image/webp', 'image/gif'];

/// The most a program may copy, in bytes: as text, as a picture for the
/// device's clipboard, and as anything else.
const _textLimit = 16 << 20, _pictureLimit = 32 << 20, _dataLimit = 128 << 20;

/// How long a program may take to go on with a copy.
const _patience = Duration(seconds: 10);

/// Something a program copied, which others can paste.
abstract class _Copy {
  /// What it can be pasted as, by MIME type.
  List<String> get types;

  /// Whether it can't be pasted any more.
  bool get gone;

  /// Another copy took its place.
  void cancel();

  /// The copy as [type]; null when none came in time, or more than [limit]
  /// bytes.
  Future<Uint8List?> read(String type, {int limit = _dataLimit});

  /// Writes the copy as [type] to [fd], and closes it.
  void send(String type, Fd fd);
}

/// Writes [bytes] to what a program pastes from, and closes it.
Future<void> _writeTo(Fd fd, Uint8List? bytes) async {
  try {
    if (bytes != null && bytes.isNotEmpty) await fd.file.writeFrom(bytes);
  } on FileSystemException {
    // The program stopped reading.
  } finally {
    fd.close();
  }
}

/// The picture on the device's clipboard, read when a program pastes it.
class _DevicePicture implements _Copy {
  _DevicePicture(this._clipboard, this.types);
  final SharedClipboard _clipboard;

  @override
  final List<String> types;

  @override
  bool gone = false;

  @override
  void cancel() => gone = true;

  @override
  Future<Uint8List?> read(String type, {int limit = _dataLimit}) async {
    if (gone || !types.contains(type)) return null;
    try {
      final bytes = await _clipboard.readPicture(type);
      return bytes == null || bytes.length > limit ? null : bytes;
    } on Object {
      return null;
    }
  }

  @override
  void send(String type, Fd fd) =>
      unawaited(read(type).then((bytes) => _writeTo(fd, bytes)));
}

/// What Linux programs paste: a program's own data, while it offers no text,
/// or else the device's clipboard.
class _Selection {
  _Selection(this.compositor);
  final LinuxCompositor compositor;

  /// Each program's data devices.
  final _devices = <Client, List<WlDataDevice>>{};

  /// A copy that isn't text: a program's, or a picture on the device's
  /// clipboard. Null while the text on the device's clipboard is what's
  /// pasted.
  _Copy? _program;

  /// The device's clipboard when it was last looked at, or when [_program]
  /// was copied: one copied there since is newer.
  Future<Object?> _stamp = Future.value();

  /// Whether a program's text is on its way to the device's clipboard,
  /// where it'll be the newest.
  bool _writing = false;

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

  /// Looks at the device's clipboard again: something copied there since,
  /// such as text in Notes or a picture in an Android app, takes the place
  /// of a program's copy.
  Future<void> refresh() async {
    final clipboard = compositor.clipboard;
    if (clipboard == null || _writing) return;
    final copies = _copies;
    final before = await _stamp, now = await _readStamp();
    if (now == null || now == before) return;
    final types = await _readPictureTypes(clipboard);
    // A copy made meanwhile is newer still.
    if (copies != _copies || _writing) return;
    _stamp = Future.value(now);
    final old = _program;
    if (old == null && types.isEmpty) return;
    _program = types.isEmpty ? null : _DevicePicture(clipboard, types);
    old?.cancel();
    _changed();
  }

  Future<Object?> _readStamp() async {
    try {
      return await compositor.clipboard?.stamp();
    } on Object {
      return null;
    }
  }

  Future<List<String>> _readPictureTypes(SharedClipboard clipboard) async {
    if (!clipboard.hasPictures) return const [];
    try {
      return await clipboard.pictureTypes();
    } on Object {
      return const [];
    }
  }

  /// Keeps [copy] for other programs to paste. A picture goes on the
  /// device's clipboard too, for Android apps.
  void _keep(_Copy copy) {
    _program = copy;
    _stamp = _share(copy);
    _changed();
  }

  /// Puts [copy] on the device's clipboard if it's a picture; the stamp the
  /// clipboard has then.
  Future<Object?> _share(_Copy copy) async {
    final before = await _readStamp();
    final clipboard = compositor.clipboard;
    final type = _pictureTypes.where(copy.types.contains).firstOrNull;
    if (clipboard == null || !clipboard.hasPictures || type == null) {
      return before;
    }
    final bytes = await copy.read(type, limit: _pictureLimit);
    if (bytes == null || bytes.isEmpty || _program != copy) return before;
    // Something copied elsewhere while the program sent it is newer.
    if (await _readStamp() != before) return before;
    try {
      await clipboard.writePicture(bytes, type);
    } on Object {
      return before;
    }
    return _readStamp();
  }

  /// A program's copy is gone: the device's clipboard may still have it.
  void _fallBack() {
    _stamp = Future.value();
    _changed();
    unawaited(refresh());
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

  /// An X program copied [copy], which isn't text.
  void copied(_Copy copy) {
    set(null);
    _keep(copy);
  }

  /// A program copied [source], or with null, nothing.
  void set(_Source? source) {
    final old = _program;
    if (old != null && old != source) {
      _program = null;
      old.cancel();
    }
    if (source == null) {
      if (old != null) _fallBack();
      return;
    }
    final text = _textTypes.where(source.types.contains).firstOrNull;
    final clipboard = compositor.clipboard;
    if (text == null || clipboard == null) {
      _keep(source);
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
    final text = await source.read(type, limit: _textLimit);
    if (copy != _copies) return;
    source.cancel();
    if (text != null) {
      await _write(
        clipboard,
        utf8.decode(text, allowMalformed: true),
        secret: source.types.contains(_secretType),
      );
    }
    _changed();
  }

  Future<void> _write(
    SharedClipboard clipboard,
    String text, {
    required bool secret,
  }) async {
    _writing = true;
    try {
      await clipboard.writeText(text, secret: secret);
    } finally {
      _writing = false;
    }
  }

  /// An X program copied [text]: it goes on the device's clipboard, in
  /// place of any program's copy.
  Future<void> copiedText(String text, {bool secret = false}) async {
    final clipboard = compositor.clipboard;
    if (clipboard == null) return;
    set(null);
    final copy = ++_copies;
    await _write(clipboard, text, secret: secret);
    if (copy == _copies) _changed();
  }

  void forget(_Copy copy) {
    if (_program == copy) {
      _program = null;
      _fallBack();
    }
  }
}

/// Files dragged out of Otter's Files, by the paths programs know them by.
class _FilesSource implements _DragSource {
  _FilesSource(this._paths);
  final List<String> _paths;

  static const _type = 'text/uri-list';

  @override
  List<String> get types => const [_type];

  @override
  bool gone = false;

  // The files are the person's: a program gets them, and never takes them
  // away.
  @override
  int get dragActions => WlDataDeviceManagerDndAction.copy;

  @override
  void targeted(String? type) {}

  @override
  void chosen(int action) {}

  @override
  void dropPerformed() {}

  @override
  void finished() {}

  @override
  void cancel() => gone = true;

  @override
  Future<Uint8List?> read(String type, {int limit = _dataLimit}) async {
    if (gone || type != _type) return null;
    return utf8.encode(
      [for (final path in _paths) '${Uri.file(path, windows: false)}\r\n']
          .join(),
    );
  }

  @override
  void send(String type, Fd fd) =>
      unawaited(read(type).then((bytes) => _writeTo(fd, bytes)));
}

/// A program's `wl_data_source`: what it copied, in which types.
class _Source implements _DragSource {
  _Source(this.resource);
  final WlDataSource resource;
  @override
  final types = <String>[];
  bool cancelled = false;

  /// What may be done with it once dropped, as
  /// [WlDataDeviceManagerDndAction] bits. A program that doesn't say copies.
  @override
  int dragActions = WlDataDeviceManagerDndAction.copy;

  /// Whether the program can still be told how its drag goes, which old
  /// ones aren't.
  bool get _hears => !gone && resource.version >= 3;

  @override
  void targeted(String? type) {
    if (!gone) resource.sendTarget(type);
  }

  @override
  void chosen(int action) {
    if (_hears) resource.sendAction(action);
  }

  @override
  void dropPerformed() {
    if (_hears) resource.sendDndDropPerformed();
  }

  @override
  void finished() {
    if (_hears) resource.sendDndFinished();
  }

  @override
  bool get gone => cancelled || resource.destroyed;

  /// Tells the program its copy was replaced, once.
  @override
  void cancel() {
    if (cancelled || resource.destroyed) return;
    cancelled = true;
    resource.sendCancelled();
  }

  // The connection closes Otter's copy of [fd] once it's sent.
  @override
  void send(String type, Fd fd) => resource.sendSend(type, fd);

  /// Asks the program for its data as [type].
  @override
  Future<Uint8List?> read(String type, {int limit = _dataLimit}) async {
    if (resource.destroyed) return null;
    final (near, far) = await _socketPair();
    resource.sendSend(type, Fd.socket(far));
    final bytes = BytesBuilder(copy: false);
    final done = Completer<bool>();
    void stop() {
      if (!done.isCompleted) done.complete(false);
    }

    var waiting = Timer(_patience, stop);
    final subscription = near.listen(
      (event) {
        switch (event) {
          case RawSocketEvent.read:
            final chunk = near.read();
            if (chunk == null) return;
            bytes.add(chunk);
            waiting.cancel();
            waiting = Timer(_patience, stop);
            if (bytes.length > limit) stop();
          case RawSocketEvent.readClosed:
          case RawSocketEvent.closed:
            if (!done.isCompleted) done.complete(true);
          case RawSocketEvent.write:
        }
      },
      onError: (Object _) => stop(),
      onDone: () {
        if (!done.isCompleted) done.complete(true);
      },
    );
    final whole = await done.future;
    waiting.cancel();
    await subscription.cancel();
    await near.close();
    return whole ? bytes.takeBytes() : null;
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
      ..onDestroy(() {
        selection.forget(source);
        selection.compositor._seat.forgetSource(source);
      });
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

  @override
  void setActions(WlDataSource resource, int dndActions) =>
      source.dragActions = dndActions;
}

class _DataDeviceHandler extends WlDataDeviceHandler {
  _DataDeviceHandler(this.selection);
  final _Selection selection;

  @override
  void startDrag(
    WlDataDevice resource,
    WlDataSource? source,
    WlSurface origin,
    WlSurface? icon,
    int serial,
  ) {
    final picture = icon == null ? null : _surfaceOf(icon);
    if (picture != null && (picture._role ?? _dragRole) != _dragRole) {
      resource.postError(WlDataDeviceError.role, 'the icon has another role');
      return;
    }
    final handler = source?.handler;
    selection.compositor._seat.startDrag(
      resource.client,
      handler is _DataSourceHandler ? handler.source : null,
      picture,
      serial,
    );
  }

  static const _dragRole = 'drag icon';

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
  final _Copy? source;

  @override
  void receive(WlDataOffer resource, String mimeType, Fd fd) {
    final source = this.source;
    if (source != null) {
      if (source.gone) {
        fd.close();
      } else {
        source.send(mimeType, fd);
      }
      return;
    }
    unawaited(_paste(fd));
  }

  Future<void> _paste(Fd fd) async {
    String? text;
    try {
      text = await selection.compositor.clipboard?.readText();
    } on Object {
      text = null;
    }
    await _writeTo(fd, text == null ? null : utf8.encode(text));
  }
}
