import 'package:wayland_server/wayland_server.dart';

/// Who draws a window's title bar, in KDE's words.
abstract final class KdeDecorationMode {
  static const none = 0;

  /// The program.
  static const client = 1;

  /// The desktop.
  static const server = 2;
}

/// KDE's own protocol for who draws a window's title bar, older than
/// `xdg-decoration` and the only one GTK knows. Without it, GTK draws a
/// title bar for every window.
final class KdeDecorationManager extends Resource {
  KdeDecorationManager(super.client, super.id, super.version);

  static const iface = Interface(
    'org_kde_kwin_server_decoration_manager',
    1,
    requests: [
      Message('create', [
        Arg('id', ArgType.newId, interface: 'org_kde_kwin_server_decoration'),
        Arg('surface', ArgType.object, interface: 'wl_surface'),
      ]),
    ],
    events: [
      Message('default_mode', [Arg('mode', ArgType.uint)]),
    ],
  );

  @override
  Interface get interface => iface;

  /// Hears each window's new object.
  void Function(KdeDecoration id, WlSurface surface)? onCreate;

  @override
  void dispatch(int opcode, List<Object?> args) {
    if (opcode == 0) {
      onCreate?.call(args[0] as KdeDecoration, args[1] as WlSurface);
    }
  }

  /// What the desktop prefers for every window.
  void sendDefaultMode(int mode) => post(0, [mode]);
}

/// Who draws the title bar of one window.
final class KdeDecoration extends Resource {
  KdeDecoration(super.client, super.id, super.version);

  static const iface = Interface(
    'org_kde_kwin_server_decoration',
    1,
    requests: [
      Message('release', [], destructor: true),
      Message('request_mode', [Arg('mode', ArgType.uint)]),
    ],
    events: [
      Message('mode', [Arg('mode', ArgType.uint)]),
    ],
  );

  @override
  Interface get interface => iface;

  /// Hears what the program wants.
  void Function(int mode)? onRequestMode;

  @override
  void dispatch(int opcode, List<Object?> args) {
    if (opcode == 1) onRequestMode?.call(args[0] as int);
  }

  /// What the program gets.
  void sendMode(int mode) => post(0, [mode]);
}

/// The interfaces above, by name.
const Map<String, ResourceFactory> kdeDecorationInterfaces = {
  'org_kde_kwin_server_decoration_manager': KdeDecorationManager.new,
  'org_kde_kwin_server_decoration': KdeDecoration.new,
};
