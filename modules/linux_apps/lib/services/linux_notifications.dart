import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

/// Something a Linux program tells the person.
@immutable
class LinuxNotice {
  const LinuxNotice({
    required this.id,
    required this.program,
    required this.title,
    required this.body,
    this.entry,
    this.actions = const [],
    this.reply,
    this.progress,
  });

  final int id;

  /// What the program calls itself, which may be empty.
  final String program;

  /// The id of the program's desktop entry, where it says.
  final String? entry;
  final String title, body;

  /// Its buttons: what the program knows each by, and its label.
  final List<(String, String)> actions;

  /// What the program calls answering it in place, as a chat does; null when
  /// it takes no answer.
  final String? reply;

  /// How far what it's about has come, from 0 to 100.
  final int? progress;
}

/// Takes the notifications of Linux programs, as their desktop: it's
/// `org.freedesktop.Notifications` on Debian's session bus.
class LinuxNotifications {
  LinuxNotifications({this.log});

  /// A program shows a notification, or changes one with the same id.
  void Function(LinuxNotice notice)? onShow;

  /// A program took its notification back.
  void Function(int id)? onGone;

  /// Makes a token that lets a program bring its window forward for what the
  /// person did with its notification.
  String Function()? activationToken;

  /// Hears when the bus can't be used; never what programs say.
  final void Function(String message)? log;

  /// A program in a loop could fill the panel: past this many, the oldest
  /// goes.
  static const limit = 50;

  /// Text past this isn't shown.
  static const longest = 2000;

  DBusClient? _client;
  _Server? _server;
  bool _disposed = false;
  int _last = 0;

  /// The notices that show, with the actions each has, oldest first.
  final _shown = <int, Set<String>>{};

  /// Takes them from the bus at [socket] from now on.
  Future<void> connect(String socket) async {
    await _leave();
    if (_disposed) return;
    final client = _client = DBusClient(
      DBusAddress.unix(path: socket),
      // PRoot makes everyone root in there.
      authClient: DBusAuthClient(uid: '0', requestUnixFd: false),
      introspectable: false,
    );
    final server = _server = _Server(this);
    try {
      await () async {
        await client.registerObject(server);
        await client.requestName(
          _Server.name,
          flags: {DBusRequestNameFlag.doNotQueue},
        );
      }().timeout(const Duration(seconds: 10));
    } on Object catch (error) {
      log?.call('notifications: ${error.runtimeType}');
      if (_client == client) await _leave();
    }
  }

  /// The person opened notice [id].
  void opened(int id) => act(id, 'default');

  /// The person pressed the button the program knows as [action].
  void act(int id, String action) {
    if (_shown[id]?.contains(action) ?? false) {
      _allow(id);
      _tell('ActionInvoked', [DBusUint32(id), DBusString(action)]);
    }
  }

  /// The person answered notice [id] with [text]. Fails when the program
  /// can't hear it any more, so the text isn't lost.
  Future<void> reply(int id, String text) async {
    final server = _server;
    if (server == null || !(_shown[id]?.contains(_reply) ?? false)) {
      throw StateError('Nobody takes this answer');
    }
    _allow(id);
    await server.emitSignal(_Server.name, 'NotificationReplied', [
      DBusUint32(id),
      DBusString(text),
    ]);
  }

  /// Lets notice [id]'s program bring its window forward.
  void _allow(int id) {
    if (activationToken?.call() case final token?) {
      _tell('ActivationToken', [DBusUint32(id), DBusString(token)]);
    }
  }

  /// The person is done with notice [id].
  void dismissed(int id) => _close(id, _dismissed);

  /// The action of a program that takes an answer in place, as KDE has it.
  static const _reply = 'inline-reply';

  static const _expired = 1, _dismissed = 2, _taken = 3;

  void _close(int id, int reason) {
    if (_shown.remove(id) == null) return;
    _tell('NotificationClosed', [DBusUint32(id), DBusUint32(reason)]);
  }

  void _tell(String signal, List<DBusValue> values) {
    final server = _server;
    if (server == null) return;
    unawaited(
      server.emitSignal(_Server.name, signal, values).catchError((Object _) {
        // The bus is gone, and the programs with it.
      }),
    );
  }

  int _notify(List<DBusValue> values) {
    String text(int i) {
      final all = values[i].asString().trim();
      return all.length > longest ? '${all.substring(0, longest)}…' : all;
    }

    // One to change, if it still shows.
    final replaced = values[1].asUint32();
    final id = _shown.containsKey(replaced) ? replaced : ++_last;
    final words = values[5].asStringArray().toList();
    final actions = [
      for (var i = 0; i + 1 < words.length; i += 2) (words[i], words[i + 1]),
    ];
    final hints = values[6].asStringVariantDict();
    final entry = switch (hints['desktop-entry']) {
      DBusString(:final value) when value.isNotEmpty => value,
      _ => null,
    };
    final progress = switch (hints['value']) {
      DBusInt32(:final value) => value,
      DBusUint32(:final value) => value,
      _ => null,
    };
    _shown
      ..remove(id)
      ..[id] = {for (final (action, _) in actions) action};
    onShow?.call(
      LinuxNotice(
        id: id,
        program: text(0),
        entry: entry,
        title: text(3),
        body: text(4),
        actions: [
          for (final (action, label) in actions)
            if (action != 'default' &&
                action != _reply &&
                label.trim().isNotEmpty)
              (action, label),
        ],
        reply: actions
            .where((action) => action.$1 == _reply)
            .firstOrNull
            ?.$2
            .trim(),
        progress: progress?.clamp(0, 100),
      ),
    );
    if (_shown.length > limit) {
      final oldest = _shown.keys.first;
      _close(oldest, _expired);
      onGone?.call(oldest);
    }
    return id;
  }

  void _takeBack(int id) {
    if (!_shown.containsKey(id)) return;
    _close(id, _taken);
    onGone?.call(id);
  }

  Future<void> _leave() async {
    final client = _client;
    _client = null;
    _server = null;
    await client?.close();
  }

  Future<void> dispose() async {
    _disposed = true;
    await _leave();
  }
}

class _Server extends DBusObject {
  _Server(this._owner)
    : super(DBusObjectPath('/org/freedesktop/Notifications'));
  final LinuxNotifications _owner;

  static const name = 'org.freedesktop.Notifications';

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != null && call.interface != name) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch ((call.name, call.signature.value)) {
      case ('Notify', 'susssasa{sv}i'):
        return DBusMethodSuccessResponse([
          DBusUint32(_owner._notify(call.values)),
        ]);
      case ('CloseNotification', 'u'):
        _owner._takeBack(call.values.single.asUint32());
        return DBusMethodSuccessResponse();
      case ('GetCapabilities', ''):
        return DBusMethodSuccessResponse([
          DBusArray.string(const [
            'actions',
            'body',
            'inline-reply',
            'persistence',
          ]),
        ]);
      case ('GetServerInformation', ''):
        return DBusMethodSuccessResponse(const [
          DBusString('Otter'),
          DBusString('SoFluffyOS'),
          DBusString('1'),
          DBusString('1.2'),
        ]);
      case ('Notify' || 'CloseNotification', _):
        return DBusMethodErrorResponse.invalidArgs();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}
