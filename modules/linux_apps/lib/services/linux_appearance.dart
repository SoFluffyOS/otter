import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:otter_linux_apps/services/own_files.dart';
import 'package:otter_linux_apps/services/qt_colors.dart';

/// Tells Linux programs whether Otter is light or dark, and its accent color.
/// Most ask over the session bus, where desktops answer as
/// `org.freedesktop.portal.Settings`, and follow a change while they are open.
/// GTK's older ones read a file as they start, and Qt's do too.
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

  /// For KDE's programs, which look here before they take their own.
  static const _schemes = 'usr/local/share/color-schemes';

  /// The service of Debian's own portal, which the bus starts when asked. It
  /// comes along with many programs, and asks others for the settings: these
  /// make Otter the first of them. The rest stays as Debian has it.
  static const _portal =
      'usr/share/dbus-1/services/org.freedesktop.portal.Desktop.service';

  static const _portalFiles = {
    'usr/local/share/xdg-desktop-portal/portals/otter.portal':
        '''
$ownFileMark
[portal]
DBusName=${_Server.backendName}
Interfaces=${_Server._backend}
''',
    'etc/xdg/xdg-desktop-portal/portals.conf':
        '''
$ownFileMark
[preferred]
${_Server._backend}=otter;gtk
''',
  };

  /// Whether Otter is dark. Null until it's known.
  bool? get dark => _dark;
  bool? _dark;

  /// The color of what is selected. Null until it's known.
  DesktopAccent? get accent => _accent;
  DesktopAccent? _accent;

  /// Otter looks like this from now on.
  void follow({required bool dark, required DesktopAccent accent}) {
    final changed = [
      if (dark != _dark) _Server.scheme,
      if (accent != _accent || dark != _dark) _Server.accent,
    ];
    if (changed.isEmpty || _disposed) return;
    _dark = dark;
    _accent = accent;
    check();
    unawaited(
      _server
          ?.changed(changed)
          .catchError(
            (Object error) => log?.call('appearance: ${error.runtimeType}'),
          ),
    );
  }

  bool _disposed = false;
  DBusClient? _client;
  _Server? _server;

  /// Writes it down for GTK's programs, Qt's and the portal, once Debian is
  /// there.
  void check() {
    final (dark, accent) = (_dark, _accent);
    if (dark == null || accent == null) return;
    if (!Directory('$root/etc').existsSync()) return;
    final files = {
      for (final path in _settings) path: text(dark: dark),
      _qt: qtColors(dark: dark, accent: accent.color(dark)),
      '$_schemes/BreezeDark.colors': kdeScheme(dark: true, accent: accent.dark),
      '$_schemes/BreezeLight.colors': kdeScheme(
        dark: false,
        accent: accent.light,
      ),
      ..._portalFiles,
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
    if (_disposed) return;
    // Debian's own does more, and can't start while the name is taken.
    final alone = !File('$root/$_portal').existsSync();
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
        for (final name in [_Server.backendName, if (alone) _Server.name]) {
          await client.requestName(
            name,
            flags: {DBusRequestNameFlag.doNotQueue},
          );
        }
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

  /// What Debian's own portal asks.
  static const backendName = 'org.freedesktop.impl.portal.desktop.otter';
  static const _backend = 'org.freedesktop.impl.portal.Settings';
  static const _interfaces = {_interface, _backend};

  static const _group = 'org.freedesktop.appearance';
  static const scheme = 'color-scheme', accent = 'accent-color';

  /// What programs can ask for, by its key.
  Map<String, DBusValue> get _values => {
    // 0 stands for no preference, 1 for dark and 2 for light.
    scheme: DBusUint32(switch (_owner.dark) {
      null => 0,
      true => 1,
      false => 2,
    }),
    // Red, green and blue from 0 to 1. Anything else stands for none.
    accent: DBusStruct([
      for (final part in switch (_owner.accent?.color(_owner.dark ?? false)) {
        final color? => [color.r, color.g, color.b],
        null => const [-1.0, -1.0, -1.0],
      })
        DBusDouble(part),
    ]),
  };

  static DBusUint32? _version(String interface) => switch (interface) {
    _interface => const DBusUint32(2),
    _backend => const DBusUint32(1),
    _ => null,
  };

  Future<void> changed(List<String> keys) async {
    final values = _values;
    for (final key in keys) {
      for (final interface in _interfaces) {
        await emitSignal(interface, 'SettingChanged', [
          const DBusString(_group),
          DBusString(key),
          DBusVariant(values[key]!),
        ]);
      }
    }
  }

  /// Whether [filter] asks for the one group there is: by its name, by its
  /// start and a `*`, or by asking for all.
  static bool _matches(String filter) =>
      filter.isEmpty ||
      filter == _group ||
      filter.endsWith('*') &&
          _group.startsWith(filter.substring(0, filter.length - 1));

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (!_interfaces.contains(call.interface ?? _interface)) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch ((call.name, call.signature.value)) {
      case ('Read' || 'ReadOne', 'ss'):
        final [group, key] = [for (final v in call.values) v.asString()];
        final value = group == _group ? _values[key] : null;
        if (value == null) {
          return DBusMethodErrorResponse(
            'org.freedesktop.portal.Error.NotFound',
            [const DBusString('Requested setting not found')],
          );
        }
        // The older one wraps its answer twice, and programs expect it.
        return DBusMethodSuccessResponse([
          if (call.name == 'Read' && call.interface != _backend)
            DBusVariant(DBusVariant(value))
          else
            DBusVariant(value),
        ]);
      case ('ReadAll', 'as'):
        final filters = call.values.single.asStringArray();
        return DBusMethodSuccessResponse([
          DBusDict(DBusSignature('s'), DBusSignature('a{sv}'), {
            if (filters.isEmpty || filters.any(_matches))
              const DBusString(_group): DBusDict.stringVariant(_values),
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
      switch (_version(interface)) {
        final version? when name == 'version' => DBusGetPropertyResponse(
          version,
        ),
        _ => DBusMethodErrorResponse.unknownProperty(),
      };

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async =>
      DBusGetAllPropertiesResponse({'version': ?_version(interface)});
}
