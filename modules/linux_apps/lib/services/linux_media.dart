import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dbus/dbus.dart';
import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';

/// What Linux programs play, for the desktop's media controls. Players say so
/// on Debian's session bus, by the MPRIS interface.
class LinuxMedia extends ChangeNotifier implements MediaProvider {
  LinuxMedia({
    required this.fileOf,
    this.appNamed,
    this.log,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Finds the device's file that Debian calls so, for covers.
  final String? Function(String path) fileOf;

  /// Finds a player's app by its desktop entry or what it calls itself.
  final AppId? Function({String? entry, required String name})? appNamed;

  /// Hears when the bus can't be used; never what plays.
  final void Function(String message)? log;
  final DateTime Function() _clock;

  static const _prefix = 'org.mpris.MediaPlayer2.';
  static const _base = 'org.mpris.MediaPlayer2';
  static const _playerInterface = 'org.mpris.MediaPlayer2.Player';

  /// It speaks for the other players, which are here already.
  static const _proxy = '${_prefix}playerctld';
  static final _path = DBusObjectPath('/org/mpris/MediaPlayer2');

  /// A player that doesn't answer in this long is left as it was.
  static const patience = Duration(seconds: 5);

  /// A player that changes all the time is read no more often than this.
  static const pace = Duration(milliseconds: 250);

  /// A cover's file can't be larger, and it's kept no wider than [coverSide].
  static const largestCover = 8 * 1024 * 1024;
  static const coverSide = 256;

  /// Text past this isn't shown.
  static const longest = 500;

  DBusClient? _client;
  final _listening = <StreamSubscription<Object?>>[];
  bool _disposed = false;

  /// The players by their name on the bus. The one that started to play last
  /// is at the end.
  final _players = <String, _Player>{};

  /// Follows the players on the bus at [socket] from now on.
  Future<void> connect(String socket) async {
    await disconnect();
    if (_disposed) return;
    final client = _client = DBusClient(
      DBusAddress.unix(path: socket),
      // PRoot makes everyone root in there.
      authClient: DBusAuthClient(uid: '0', requestUnixFd: false),
      introspectable: false,
    );
    _listening
      ..add(
        client.nameOwnerChanged.listen((change) {
          if (!_isPlayer(change.name)) return;
          _remove(change.name);
          if (change.newOwner case final owner?) _add(change.name, owner);
        }),
      )
      // Players tell of a change here, but the place in the song isn't part
      // of it. So each is read again.
      ..add(
        DBusSignalStream(client, path: _path).listen((signal) {
          for (final player in _players.values) {
            if (player.owner == signal.sender) unawaited(_read(player));
          }
        }),
      );
    try {
      for (final name in await client.listNames().timeout(patience)) {
        if (!_isPlayer(name) || _players.containsKey(name)) continue;
        final owner = await client.getNameOwner(name).timeout(patience);
        if (client != _client) return;
        if (owner != null && !_players.containsKey(name)) _add(name, owner);
      }
    } on Object catch (error) {
      log?.call('media: ${error.runtimeType}');
      if (_client == client) await disconnect();
    }
  }

  /// The bus ended, and with it what plays.
  Future<void> disconnect() async {
    final client = _client;
    _client = null;
    final listening = _listening.toList();
    _listening.clear();
    _players.clear();
    _choose();
    for (final subscription in listening) {
      unawaited(subscription.cancel().catchError((Object _) {}));
    }
    await client?.close();
  }

  static bool _isPlayer(String name) =>
      name.startsWith(_prefix) && name != _proxy;

  void _add(String name, String owner) {
    final client = _client;
    if (client == null) return;
    final player = _players[name] = _Player(
      name,
      owner,
      DBusRemoteObject(client, name: owner, path: _path),
    );
    unawaited(_read(player));
  }

  void _remove(String name) {
    if (_players.remove(name) != null) _choose();
  }

  bool _follows(_Player player) => identical(_players[player.name], player);

  /// Asks [player] what it plays. Asked again meanwhile, it does so once more.
  Future<void> _read(_Player player) async {
    if (player.reading) {
      player.again = true;
      return;
    }
    player.reading = true;
    do {
      player.again = false;
      try {
        await _readOnce(player);
      } on Object {
        // It left, or doesn't answer.
      }
      if (player.again) await Future<void>.delayed(pace);
    } while (player.again && _follows(player));
    player.reading = false;
  }

  Future<void> _readOnce(_Player player) async {
    if (player.app == null) {
      var about = const <String, DBusValue>{};
      try {
        about = await player.remote.getAllProperties(_base).timeout(patience);
      } on DBusMethodResponseException {
        // Its name on the bus has to do.
      }
      final title = _text(about['Identity']);
      // Some add a number, as they can run twice.
      final name = title.isNotEmpty
          ? title
          : player.name.substring(_prefix.length).split('.').first;
      final entry = _text(about['DesktopEntry']);
      player
        ..title = name
        ..app =
            appNamed?.call(entry: entry.isEmpty ? null : entry, name: name) ??
            AppId('linux-media:$name');
    }
    final now = await player.remote
        .getAllProperties(_playerInterface)
        .timeout(patience);
    final at = _clock();
    final about = switch (now['Metadata']) {
      final DBusDict all when all.signature == DBusSignature('a{sv}') =>
        all.asStringVariantDict(),
      _ => const <String, DBusValue>{},
    };
    await _readCover(player, _text(about['mpris:artUrl'], whole: true));
    if (!_follows(player)) return;

    final playing = _text(now['PlaybackStatus']) == 'Playing';
    var title = _text(about['xesam:title']);
    if (title.isEmpty) title = _fileName(about['xesam:url']);
    final nothing =
        !playing && (title.isEmpty || _text(now['PlaybackStatus']) != 'Paused');
    final length = _time(about['mpris:length']);
    bool can(String what) => now[what] == const DBusBoolean(true);
    final controlled = now['CanControl'] != const DBusBoolean(false);
    // To go somewhere in the song, its id has to be known.
    player.track = switch (about['mpris:trackid']) {
      final DBusObjectPath path => path,
      DBusString(:final value) when value.startsWith('/') => _track(value),
      _ => null,
    };
    final started = playing && !(player.media?.playing ?? false);
    player.media = nothing
        ? null
        : DesktopMedia(
            app: player.app!,
            appName: player.title,
            title: title,
            artist: _names(about['xesam:artist']),
            artwork: player.cover,
            playing: playing,
            position: _time(now['Position']),
            positionAt: at,
            duration: length,
            commands: {
              if (controlled) ...{
                if (can('CanPlay')) MediaCommand.play,
                if (can('CanPause')) MediaCommand.pause,
                if (can('CanGoNext')) MediaCommand.next,
                if (can('CanGoPrevious')) MediaCommand.previous,
                if (can('CanSeek') && player.track != null) MediaCommand.seek,
              },
            },
          );
    if (started) {
      _players
        ..remove(player.name)
        ..[player.name] = player;
    }
    _choose();
  }

  /// Reads the cover at [link] when it's another one: a file's, or one the
  /// link holds itself. Otter fetches nothing from the network for it.
  Future<void> _readCover(_Player player, String link) async {
    if (link.startsWith('data:')) return _readHeld(player, link);
    final path = _pathIn(link);
    final device = path == null ? null : fileOf(path);
    if (device == null) {
      player
        ..cover = null
        ..coverFrom = null;
      return;
    }
    try {
      final file = File(device);
      final stat = file.statSync();
      final from = '$link ${stat.modified} ${stat.size}';
      if (from == player.coverFrom) return;
      player
        ..cover = null
        ..coverFrom = from;
      if (stat.type != FileSystemEntityType.file || stat.size > largestCover) {
        return;
      }
      player.cover = await _small(await file.readAsBytes());
    } on Object {
      // Without a cover, or with one that can't be drawn.
    }
  }

  Future<void> _readHeld(_Player player, String link) async {
    if (link == player.coverFrom) return;
    player
      ..cover = null
      ..coverFrom = link;
    // Four letters hold three bytes.
    if (link.length > largestCover ~/ 3 * 4) return;
    try {
      player.cover = await _small(UriData.parse(link).contentAsBytes());
    } on Object {
      // Nor with this one.
    }
  }

  /// The picture in [bytes], at the size it shows.
  static Future<Uint8List?> _small(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final picture = await ui.ImageDescriptor.encoded(buffer);
    try {
      final wide = picture.width >= picture.height;
      final large = (wide ? picture.width : picture.height) > coverSide;
      final codec = await picture.instantiateCodec(
        targetWidth: large && wide ? coverSide : null,
        targetHeight: large && !wide ? coverSide : null,
      );
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return png?.buffer.asUint8List();
    } finally {
      picture.dispose();
      buffer.dispose();
    }
  }

  static String _text(DBusValue? value, {bool whole = false}) {
    if (value is! DBusString) return '';
    final text = value.value.trim();
    return whole || text.length <= longest
        ? text
        : '${text.substring(0, longest)}…';
  }

  /// The file [link] leads to, if it's to one in Debian.
  static String? _pathIn(String link) {
    try {
      final uri = Uri.parse(link);
      if (!uri.isScheme('file') || uri.host.isNotEmpty) return null;
      return uri.toFilePath(windows: false);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    } on UnsupportedError {
      return null;
    }
  }

  static String? _names(DBusValue? value) {
    final names = switch (value) {
      final DBusArray all when all.childSignature == DBusSignature('s') =>
        all.asStringArray().where((name) => name.trim().isNotEmpty).join(', '),
      DBusString(:final value) => value,
      _ => '',
    };
    final text = _text(DBusString(names));
    return text.isEmpty ? null : text;
  }

  /// What a song without a title shows: its file.
  static String _fileName(DBusValue? link) {
    final path = _pathIn(_text(link, whole: true)) ?? '';
    return _text(DBusString(path.split('/').last));
  }

  /// A time in microseconds, which players write in more than one way.
  static Duration? _time(DBusValue? value) {
    final time = switch (value) {
      DBusInt64(:final value) => value,
      DBusUint64(:final value) => value,
      DBusInt32(:final value) => value,
      DBusUint32(:final value) => value,
      DBusDouble(:final value) when value.isFinite => value.round(),
      _ => null,
    };
    return time == null || time < 0 ? null : Duration(microseconds: time);
  }

  static DBusObjectPath? _track(String path) {
    try {
      return DBusObjectPath(path);
    } on FormatException {
      return null;
    }
  }

  DesktopMedia? _nowPlaying;
  _Player? _player;

  @override
  DesktopMedia? get nowPlaying => _nowPlaying;

  /// Shows the player that started last, one that plays before any that's
  /// paused.
  void _choose() {
    _player = null;
    for (final player in _players.values) {
      final media = player.media;
      if (media == null) continue;
      final best = _player?.media;
      if (best == null || media.playing || !best.playing) _player = player;
    }
    final media = _player?.media;
    if (identical(media, _nowPlaying) || _disposed) return;
    _nowPlaying = media;
    notifyListeners();
  }

  @override
  void play() => _ask('Play');

  @override
  void pause() => _ask('Pause');

  @override
  void next() => _ask('Next');

  @override
  void previous() => _ask('Previous');

  @override
  void seek(Duration position) {
    if (_player?.track case final track?) {
      _ask('SetPosition', [track, DBusInt64(position.inMicroseconds)]);
    }
  }

  void _ask(String command, [List<DBusValue> values = const []]) {
    final player = _player;
    if (player == null) return;
    unawaited(() async {
      try {
        await player.remote
            .callMethod(_playerInterface, command, values)
            .timeout(patience);
      } on Object {
        // It left, or can't do it now.
      }
      // Not every player says that it did.
      if (_follows(player)) await _read(player);
    }());
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(disconnect());
    super.dispose();
  }
}

class _Player {
  _Player(this.name, this.owner, this.remote);

  /// What it's known by, and its own address, on the bus.
  final String name, owner;
  final DBusRemoteObject remote;

  AppId? app;
  String title = '';

  /// What it plays, or null for nothing.
  DesktopMedia? media;
  DBusObjectPath? track;

  /// The cover, and the file it's from.
  Uint8List? cover;
  String? coverFrom;

  bool reading = false, again = false;
}
