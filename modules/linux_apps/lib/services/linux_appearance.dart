import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:otter_linux_apps/services/own_files.dart';
import 'package:otter_linux_apps/services/qt_colors.dart';

/// Tells Linux programs whether Otter is light or dark. Most ask over the
/// session bus, where desktops answer as `org.freedesktop.portal.Settings`,
/// and follow a change while they are open. GTK's older ones read a file as
/// they start, and Qt's do too.
class LinuxAppearance {
  LinuxAppearance({required this.root, this.log});

  /// The Linux root folder on the device.
  final String root;

  /// Hears what goes wrong.
  final void Function(String message)? log;

  /// For GTK, and for Qt below. Defaults, so that a person's own choice still
  /// counts.
  static const _settings = [
    'etc/gtk-3.0/settings.ini',
    'etc/gtk-4.0/settings.ini',
  ];

  static const _qt = 'etc/xdg/kdeglobals';

  /// The service of Debian's own portal, which the bus starts when asked.
  static const _portal =
      'usr/share/dbus-1/services/org.freedesktop.portal.Desktop.service';

  /// Whether Otter is dark. Null until it's known.
  bool? get dark => _dark;
  bool? _dark;
  set dark(bool? value) {
    if (value == _dark || _disposed) return;
    _dark = value;
    check();
    unawaited(
      _server?.changed().catchError(
        (Object error) => log?.call('appearance: ${error.runtimeType}'),
      ),
    );
  }

  bool _disposed = false;
  DBusClient? _client;
  _Server? _server;

  /// Writes it down for GTK's programs and Qt's, once Debian is there.
  void check() {
    final dark = _dark;
    if (dark == null || !Directory('$root/etc').existsSync()) return;
    final files = {
      for (final path in _settings) path: text(dark: dark),
      _qt: qtColors(dark: dark),
    };
    for (final MapEntry(key: path, value: text) in files.entries) {
      try {
        writeOwnFile(root, path, text);
      } on FileSystemException catch (error) {
        log?.call('appearance: ${error.osError?.message}');
      }
    }
  }

  @visibleForTesting
  static String text({required bool dark}) =>
      '''
$ownFileMark
[Settings]
gtk-application-prefer-dark-theme=$dark
''';

  /// Answers programs on the bus at [socket] from now on.
  Future<void> connect(String socket) async {
    await disconnect();
    // Debian's own does more, and can't start while the name is taken.
    if (_disposed || File('$root/$_portal').existsSync()) return;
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
      log?.call('appearance: ${error.runtimeType}');
      if (_client == client) await disconnect();
    }
  }

  /// The bus ended.
  Future<void> disconnect() async {
    final client = _client;
    _client = null;
    _server = null;
    await client?.close();
  }

  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
  }
}

class _Server extends DBusObject {
  _Server(this._owner)
    : super(DBusObjectPath('/org/freedesktop/portal/desktop'));
  final LinuxAppearance _owner;

  static const name = 'org.freedesktop.portal.Desktop';
  static const _interface = 'org.freedesktop.portal.Settings';
  static const _group = 'org.freedesktop.appearance';
  static const _key = 'color-scheme';

  /// 0 stands for no preference, 1 for dark and 2 for light.
  DBusValue get _scheme => DBusVariant(
    DBusUint32(switch (_owner.dark) {
      null => 0,
      true => 1,
      false => 2,
    }),
  );

  Future<void> changed() => emitSignal(_interface, 'SettingChanged', [
    const DBusString(_group),
    const DBusString(_key),
    _scheme,
  ]);

  /// Whether [filter] asks for the one group there is: by its name, by its
  /// start and a `*`, or by asking for all.
  static bool _matches(String filter) =>
      filter.isEmpty ||
      filter == _group ||
      filter.endsWith('*') &&
          _group.startsWith(filter.substring(0, filter.length - 1));

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != null && call.interface != _interface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch ((call.name, call.signature.value)) {
      case ('Read' || 'ReadOne', 'ss'):
        final [group, key] = [for (final v in call.values) v.asString()];
        if (group != _group || key != _key) {
          return DBusMethodErrorResponse(
            'org.freedesktop.portal.Error.NotFound',
            [const DBusString('Requested setting not found')],
          );
        }
        // The older one wraps its answer twice, and programs expect it.
        return DBusMethodSuccessResponse([
          if (call.name == 'Read') DBusVariant(_scheme) else _scheme,
        ]);
      case ('ReadAll', 'as'):
        final filters = call.values.single.asStringArray();
        return DBusMethodSuccessResponse([
          DBusDict(DBusSignature('s'), DBusSignature('a{sv}'), {
            if (filters.isEmpty || filters.any(_matches))
              const DBusString(_group): DBusDict(
                DBusSignature('s'),
                DBusSignature('v'),
                {const DBusString(_key): _scheme},
              ),
          }),
        ]);
      case ('Read' || 'ReadOne' || 'ReadAll', _):
        return DBusMethodErrorResponse.invalidArgs();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async =>
      interface == _interface && name == 'version'
      ? DBusGetPropertyResponse(const DBusUint32(2))
      : DBusMethodErrorResponse.unknownProperty();

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async =>
      DBusGetAllPropertiesResponse({
        if (interface == _interface) 'version': const DBusUint32(2),
      });
}
