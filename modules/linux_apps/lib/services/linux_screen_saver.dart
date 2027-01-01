import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

/// Programs that ask over Debian's session bus to keep the screen on, as VLC
/// does during a video: it's `org.freedesktop.ScreenSaver` there. Others ask
/// by their window, which the compositor hears.
class LinuxScreenSaver {
  LinuxScreenSaver({this.log});

  /// Hears when the bus can't be used.
  final void Function(String message)? log;

  /// Whether a program asks for it now.
  ValueListenable<bool> get held => _held;
  final _held = ValueNotifier(false);

  /// A program can't ask more often than this without taking any back.
  static const limit = 100;

  /// Who asked, by the number each was given.
  final _asked = <int, String>{};
  int _last = 0;
  bool _disposed = false;
  DBusClient? _client;
  StreamSubscription<DBusNameOwnerChangedEvent>? _leaving;

  /// Takes them from the bus at [socket] from now on.
  Future<void> connect(String socket) async {
    await disconnect();
    if (_disposed) return;
    final client = _client = DBusClient(
      DBusAddress.unix(path: socket),
      // PRoot makes everyone root in there.
      authClient: DBusAuthClient(uid: '0', requestUnixFd: false),
      introspectable: false,
    );
    // One that quits doesn't always take it back.
    _leaving = client.nameOwnerChanged.listen((change) {
      if (change.newOwner == null) left(change.name);
    });
    try {
      await () async {
        // Programs ask at either.
        for (final path in const [
          '/org/freedesktop/ScreenSaver',
          '/ScreenSaver',
        ]) {
          await client.registerObject(_Server(this, path));
        }
        await client.requestName(
          _Server.name,
          flags: {DBusRequestNameFlag.doNotQueue},
        );
      }().timeout(const Duration(seconds: 10));
    } on Object catch (error) {
      log?.call('screen saver: ${error.runtimeType}');
      if (_client == client) await disconnect();
    }
  }

  /// The bus ended, and the programs on it.
  Future<void> disconnect() async {
    final client = _client;
    final leaving = _leaving;
    _client = null;
    _leaving = null;
    _asked.clear();
    _check();
    unawaited(leaving?.cancel().catchError((Object _) {}));
    await client?.close();
  }

  /// The program the bus knows as [name] is gone.
  @visibleForTesting
  void left(String name) {
    _asked.removeWhere((_, sender) => sender == name);
    _check();
  }

  int? _ask(String sender) {
    if (_asked.length >= limit) return null;
    _asked[++_last] = sender;
    _check();
    return _last;
  }

  void _takeBack(int number, String sender) {
    if (_asked[number] == sender) _asked.remove(number);
    _check();
  }

  void _check() {
    if (!_disposed) _held.value = _asked.isNotEmpty;
  }

  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
    _held.dispose();
  }
}

class _Server extends DBusObject {
  _Server(this._owner, String path) : super(DBusObjectPath(path));
  final LinuxScreenSaver _owner;

  static const name = 'org.freedesktop.ScreenSaver';

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != null && call.interface != name) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    final sender = call.sender ?? '';
    switch ((call.name, call.signature.value)) {
      case ('Inhibit', 'ss'):
        return switch (_owner._ask(sender)) {
          final number? => DBusMethodSuccessResponse([DBusUint32(number)]),
          null => DBusMethodErrorResponse.failed('Too many'),
        };
      case ('UnInhibit', 'u'):
        _owner._takeBack(call.values.single.asUint32(), sender);
        return DBusMethodSuccessResponse();
      case ('GetActive', ''):
        return DBusMethodSuccessResponse([const DBusBoolean(false)]);
      case ('SimulateUserActivity', ''):
        return DBusMethodSuccessResponse();
      case ('Inhibit' || 'UnInhibit', _):
        return DBusMethodErrorResponse.invalidArgs();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}
