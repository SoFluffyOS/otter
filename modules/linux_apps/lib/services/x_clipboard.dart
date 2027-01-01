part of 'compositor.dart';

/// The clipboard on Xwayland's side: what X programs copy goes to the
/// device and to Wayland programs, and they paste what those copied.
class _XClipboard {
  _XClipboard(this._compositor, this._x, this._atoms, this._wm);

  final LinuxCompositor _compositor;
  final X11Connection _x;
  final _XAtoms _atoms;

  /// The window manager's own window, which owns the clipboard for others'
  /// copies and is where X programs answer.
  final int _wm;

  _Selection get _selection => _compositor._selection;

  /// Counts X programs' copies, so one read late doesn't replace a newer.
  int _copies = 0;

  /// The X program's copy being looked at: the window manager doesn't take
  /// the clipboard from it meanwhile.
  int? _reading;

  /// The names of atoms seen so far.
  final _names = <int, String>{};

  Future<String> _nameOf(int atom) async =>
      _names[atom] ??= await _x.atomName(atom);

  /// An X program took the clipboard, or the one that had it went away.
  Future<void> ownerChanged(X11Message event) async {
    final owner = event.u32(8);
    if (event.u32(12) != _atoms.clipboard || owner == _wm) return;
    final copy = ++_copies;
    if (owner == X11Atom.none) {
      if (_selection._program case final _XCopy gone) _selection.forget(gone);
      return;
    }
    _reading = copy;
    try {
      await _read(copy);
    } on Object {
      // The program, or the X server, went away.
    } finally {
      if (_reading == copy) _reading = null;
    }
  }

  /// Reads what was copied. Text goes on the device's clipboard; anything
  /// else stays with its program until another pastes it.
  Future<void> _read(int copy) async {
    final targets = (await _convert(_atoms.targets))?.cards;
    if (copy != _copies) return;
    // A program that doesn't list its types has text, if anything.
    final text = targets == null
        ? _atoms.utf8String
        : [
            _atoms.utf8String,
            X11Atom.string,
          ].where(targets.contains).firstOrNull;
    final names = await Future.wait((targets ?? const []).map(_nameOf));
    if (copy != _copies) return;
    if (text != null && _compositor.clipboard != null) {
      final value = await _convert(text, limit: _textLimit);
      if (value == null || copy != _copies) return;
      await _selection.copiedText(
        value.text(utf8Type: _atoms.utf8String),
        secret: names.contains(_secretType),
      );
      return;
    }
    _selection.copied(
      _XCopy(this, {
        for (final (i, name) in names.indexed)
          if (name.contains('/') || _textTypes.contains(name))
            name: targets![i],
      }),
    );
  }

  /// Takes the clipboard, so X programs paste what's on the device's, or
  /// what a Wayland program copied: done when an X window gets the focus,
  /// as either may have changed.
  Future<void> own() async {
    final copies = _selection._copies;
    final took = _take();
    await _selection.refresh();
    // Taken again, X programs hear that there's something new.
    if (!took || copies != _selection._copies) _take();
  }

  bool _take() {
    final program = _selection._program;
    // An X program's copy is pasted from it.
    if (_reading != null || program is _XCopy || _x.isClosed) return false;
    if (program == null && _compositor.clipboard == null) return false;
    _x.setSelectionOwner(_wm, _atoms.clipboard);
    return true;
  }

  // Reading what an X program copied.

  /// The conversion the clipboard's owner was asked for, and its answer:
  /// the property it's in, or none.
  (int, Completer<int>)? _asked;

  /// Completes when the owner put the next part in the property.
  Completer<void>? _nextPart;

  /// The conversion before: there's one property, so one at a time.
  Future<void> _before = Future.value();

  /// The owner's copy as [target]; null when it has none, or none came.
  /// [selection] is the clipboard unless it says otherwise.
  Future<X11Property?> _convert(
    int target, {
    int? selection,
    int limit = _dataLimit,
  }) {
    final value = _before.then(
      (_) => _ask(selection ?? _atoms.clipboard, target, limit),
    );
    _before = value.then((_) {}, onError: (Object _) {});
    return value;
  }

  Future<X11Property?> _ask(int selection, int target, int limit) async {
    final answer = Completer<int>();
    _asked = (target, answer);
    _x.convertSelection(_wm, selection, target, _atoms.otterSelection);
    final property = await answer.future.timeout(
      _patience,
      onTimeout: () => X11Atom.none,
    );
    _asked = null;
    if (property == X11Atom.none) return null;
    // Reading the property deletes it, which asks for the next part.
    Future<X11Property> take() {
      _nextPart = Completer();
      return _x.property(_wm, property, longs: limit ~/ 4, delete: true);
    }

    try {
      final value = await take();
      if (value.type != _atoms.incr) return value.isSet ? value : null;
      final bytes = BytesBuilder(copy: false);
      while (true) {
        await _nextPart!.future.timeout(_patience);
        final part = await take();
        if (part.bytes.isEmpty) {
          return X11Property(part.type, part.format, bytes.takeBytes());
        }
        bytes.add(part.bytes);
        if (bytes.length > limit) return null;
      }
    } on TimeoutException {
      return null;
    } finally {
      _nextPart = null;
    }
  }

  /// The clipboard's owner answered: `SelectionNotify`.
  void answered(X11Message event) {
    if (event.u32(8) != _wm) return;
    if (_asked case (final target, final answer)
        when target == event.u32(16) && !answer.isCompleted) {
      answer.complete(event.u32(20));
    }
  }

  /// A property changed: a part of a copy arrived, or was taken.
  void propertyChanged(X11Message event) {
    final window = event.u32(4), property = event.u32(8);
    final deleted = event.u8(16) == 1;
    if (window == _wm && property == _atoms.otterSelection && !deleted) {
      if (_nextPart case final part? when !part.isCompleted) part.complete();
    }
    if (deleted) {
      if (_taken[(window, property)] case final taken?
          when !taken.isCompleted) {
        taken.complete();
      }
    }
  }

  // Giving an X program what it pastes.

  /// The most sent in one property: a request's limit without BIG-REQUESTS
  /// is 256 KiB. More goes in parts.
  static const _sendLimit = 250 * 1024;

  /// Copies being sent in parts, by the window and property they go to:
  /// each completes when the program took the part before.
  final _taken = <(int, int), Completer<void>>{};

  /// An X program pastes: `SelectionRequest`.
  Future<void> pasted(X11Message event) async {
    final time = event.u32(4), requestor = event.u32(12);
    final selection = event.u32(16), target = event.u32(20);
    // Old programs name no property: the target is used.
    final property = event.u32(24) == X11Atom.none ? target : event.u32(24);
    void answer(int given) =>
        _x.selectionNotify(requestor, selection, target, given, time: time);
    final dragged = selection == _atoms.xdndSelection
        ? _compositor._xwm?._drags.target?.source
        : null;
    if ((selection != _atoms.clipboard && dragged == null) ||
        requestor == _wm) {
      return answer(X11Atom.none);
    }
    try {
      final program = dragged ?? _selection._program;
      if (target == _atoms.targets) {
        _x.setCards(requestor, property, X11Atom.atom, [
          _atoms.targets,
          if (program == null) ...[
            _atoms.utf8String,
            X11Atom.string,
            _atoms.text,
          ] else
            ...await Future.wait(program.types.map(_x.internAtom)),
        ]);
        return answer(property);
      }
      final (type, bytes) = program == null
          ? await _text(target)
          : (target, await _data(program, target));
      if (bytes == null) return answer(X11Atom.none);
      if (bytes.length <= _sendLimit) {
        _x.setText(requestor, property, type, bytes);
        return answer(property);
      }
      await _sendParts(
        requestor,
        property,
        type,
        bytes,
        started: () => answer(property),
      );
    } on Object {
      // The program, or the X server, went away.
      if (!_x.isClosed) answer(X11Atom.none);
    }
  }

  /// The device's clipboard as [target], a kind of text.
  Future<(int, Uint8List?)> _text(int target) async {
    final utf8Wanted = target == _atoms.utf8String || target == _atoms.text;
    if (!utf8Wanted && target != X11Atom.string) return (target, null);
    final text = await _compositor.clipboard?.readText();
    if (text == null) return (target, null);
    return utf8Wanted
        ? (_atoms.utf8String, utf8.encode(text))
        : (
            X11Atom.string,
            latin1.encode(
              String.fromCharCodes(text.runes.map((c) => c < 256 ? c : 0x3f)),
            ),
          );
  }

  /// What a Wayland program copied, as [target].
  Future<Uint8List?> _data(_Copy program, int target) async {
    // An X program's copy is pasted from it, never from here.
    if (program.gone || program is _XCopy) return null;
    final type = await _nameOf(target);
    return program.types.contains(type) ? program.read(type) : null;
  }

  /// Sends [bytes] in parts, each once the program took the one before:
  /// ICCCM's `INCR`. [started] tells it to begin.
  Future<void> _sendParts(
    int window,
    int property,
    int type,
    Uint8List bytes, {
    required void Function() started,
  }) async {
    final key = (window, property);
    var taken = _taken[key] = Completer();
    // Hearing of the program's windows is no loss: it goes with them.
    _x
      ..selectInput(window, LinuxXwm._windowEvents)
      ..setCards(window, property, _atoms.incr, [bytes.length]);
    started();
    try {
      // An empty part ends it.
      for (var at = 0; ; at += _sendLimit) {
        await taken.future.timeout(_patience);
        if (_taken[key] != taken) return;
        final from = math.min(at, bytes.length);
        final to = math.min(from + _sendLimit, bytes.length);
        taken = _taken[key] = Completer();
        _x.setText(
          window,
          property,
          type,
          Uint8List.sublistView(bytes, from, to),
        );
        if (from == to) return;
      }
    } on TimeoutException {
      // The program stopped reading.
    } finally {
      if (_taken[key] == taken) _taken.remove(key);
    }
  }
}

/// What an X program copied, other than text: it's asked for the data when
/// a Wayland program pastes it.
class _XCopy implements _Copy {
  _XCopy(this._clipboard, this._targets);
  final _XClipboard _clipboard;

  /// The atoms its types go by.
  final Map<String, int> _targets;

  @override
  bool gone = false;

  @override
  List<String> get types => _targets.keys.toList();

  @override
  void cancel() => gone = true;

  @override
  Future<Uint8List?> read(String type, {int limit = _dataLimit}) async {
    final target = _targets[type];
    if (gone || target == null) return null;
    try {
      return (await _clipboard._convert(target, limit: limit))?.bytes;
    } on Object {
      // The program, or the X server, went away.
      return null;
    }
  }

  @override
  void send(String type, Fd fd) =>
      unawaited(read(type).then((bytes) => _writeTo(fd, bytes)));
}
