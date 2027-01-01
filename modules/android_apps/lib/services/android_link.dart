import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// An app on the phone: its launcher activity and its name, as Android
/// gives it.
typedef PhoneApp = ({String id, String name});

/// An app that shows: the display it runs on, and its picture.
typedef AppPicture = ({int display, int texture});

/// What a finger did, with Android's own numbers for it.
enum TouchAction {
  down(0),
  up(1),
  move(2),
  cancel(3),

  /// Another finger, while one is down.
  pointerDown(5),
  pointerUp(6);

  const TouchAction(this.code);

  final int code;
}

/// The shape an app wants its window to have.
enum AppShape { any, wide, tall }

/// What Shizuku is up to: an app that has the rights of `adb shell` and lends
/// them to other apps, so the helper starts without a computer.
enum Shizuku {
  /// Not on the phone.
  missing,

  /// On the phone, but it has to be started itself.
  stopped,

  /// It runs, and hasn't asked the person about Otter yet.
  running,

  /// The person said no, for good.
  refused,

  /// It starts the helper.
  allowed,
}

/// The line to the helper that shows Android apps on displays of their
/// own. Listeners hear when the helper or the list of apps changes.
class AndroidLink extends ChangeNotifier {
  AndroidLink({this._channel = const MethodChannel(channelName)});

  static const channelName = 'dev.sofluffy.otter/apps';

  final MethodChannel _channel;

  /// Told when the app on a display closed by itself.
  ValueChanged<int>? onEnded;

  /// Told when the app on a display wants another shape.
  void Function(int display, AppShape shape)? onWants;

  /// The shape the app on [display] wants, which it may have said before it
  /// was open here.
  AppShape shapeOf(int display) => _shapes[display] ?? AppShape.any;
  final _shapes = <int, AppShape>{};

  /// Whether this Android can do it at all.
  bool get supported => _supported;
  bool _supported = false;

  /// Whether an app can run with Otter keeping the keyboard, as game controls
  /// need: see [setAlone].
  bool get canBeAlone => _canBeAlone;
  bool _canBeAlone = false;

  /// Whether the helper runs.
  bool get connected => _connected;
  bool _connected = false;

  /// The phone's apps by name.
  List<PhoneApp> get apps => _apps;
  List<PhoneApp> _apps = const [];

  /// Whether Shizuku can start the helper.
  Shizuku get shizuku => _shizuku;
  Shizuku _shizuku = Shizuku.missing;

  /// What starts the helper, from a computer.
  String get command => _command;
  String _command = '';

  bool _disposed = false;

  Future<void> start() async {
    _channel.setMethodCallHandler(_told);
    final state = await _channel.invokeMapMethod<String, Object?>('state');
    if (_disposed || state == null) return;
    _supported = state['supported']! as bool;
    _canBeAlone = state['alone']! as bool;
    _command = commandFor(state['package']! as String);
    _shizuku = Shizuku.values.byName(state['shizuku']! as String);
    notifyListeners();
    await _connect(state['connected']! as bool);
  }

  /// Has Shizuku start the helper: it asks the person the first time, and
  /// opens when it has to be started itself or said no.
  void startWithShizuku() => _tell('start', const {});

  /// Runs the helper out of Otter's own APK, in the background so it goes on
  /// once the phone is unplugged. The quotes keep the computer's shell away
  /// from what the phone's is to read.
  static String commandFor(String package) =>
      "adb shell 'CLASSPATH=\$(pm path $package | head -1 | cut -d: -f2) "
      "nohup app_process / dev.sofluffy.otter.apps.AppsHelper $package "
      "</dev/null 2>&1 &'";

  Future<void> _told(MethodCall call) async {
    switch (call.method) {
      case 'connected':
        await _connect(call.arguments as bool);
      case 'shizuku':
        if (_disposed) return;
        _shizuku = Shizuku.values.byName(call.arguments as String);
        notifyListeners();
      case 'ended':
        onEnded?.call(call.arguments as int);
      case 'wants':
        final wants = call.arguments as Map<Object?, Object?>;
        final display = wants['display']! as int;
        final shape = AppShape.values.byName(wants['shape']! as String);
        _shapes[display] = shape;
        onWants?.call(display, shape);
    }
  }

  Future<void> _connect(bool connected) async {
    if (_disposed) return;
    _connected = connected;
    notifyListeners();
    await refresh();
  }

  /// Reads the phone's apps again.
  Future<void> refresh() async {
    final found = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'list',
    );
    if (_disposed || found == null) return;
    _apps = [
      for (final app in found)
        (id: app['id']! as String, name: app['name']! as String),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    notifyListeners();
  }

  /// Opens [app] on the phone's own screen, as any launcher does. It needs no
  /// helper.
  Future<void> openOnPhone(String app) async {
    final opened = await _channel.invokeMethod<bool>('launch', {'app': app});
    // Gone or turned off since the list was read.
    if (opened != true && !_disposed) await refresh();
  }

  /// The icon of [app] as a PNG of [size] pixels, or null without one.
  Future<Uint8List?> icon(String app, int size) =>
      _channel.invokeMethod<Uint8List>('icon', {'app': app, 'size': size});

  /// Whether the desktop is on a monitor: then the phone's own screen keeps
  /// the keyboard while an app is in use there.
  set onMonitor(bool value) {
    if (value == _onMonitor) return;
    _onMonitor = value;
    _tell('monitor', {'on': value});
  }

  bool _onMonitor = false;

  /// Opens [app] on a display of [width] by [height] pixels, or gives null
  /// when Android wouldn't.
  Future<AppPicture?> open(
    String app, {
    required int width,
    required int height,
    required int density,
    bool alone = false,
  }) async {
    final opened = await _channel.invokeMapMethod<String, int>('open', {
      'app': app,
      'width': width,
      'height': height,
      'density': density,
      'alone': alone,
    });
    return switch (opened) {
      {'display': final display, 'texture': final texture} => (
        display: display,
        texture: texture,
      ),
      _ => null,
    };
  }

  /// Whether Otter keeps the keyboard while the app on [display] is touched.
  /// Android otherwise gives every key to the app after that, past Otter and
  /// its game controls.
  void setAlone(int display, {required bool alone}) =>
      _tell('alone', {'display': display, 'on': alone});

  void resize(
    int display, {
    required int width,
    required int height,
    required int density,
  }) => _tell('resize', {
    'display': display,
    'width': width,
    'height': height,
    'density': density,
  });

  /// A touch in the app's own pixels: every finger that is down, and which
  /// of them [action] is about.
  void touch(
    int display,
    TouchAction action, {
    required int index,
    required List<({int id, Offset at})> fingers,
    bool mouse = false,
  }) => _tell('touch', {
    'display': display,
    'action': action.code,
    'index': index,
    'mouse': mouse,
    'pointers': Float64List.fromList([
      for (final (:id, :at) in fingers) ...[id.toDouble(), at.dx, at.dy],
    ]),
  });

  /// The mouse's wheel at [at], in notches.
  void scroll(int display, Offset at, {double across = 0, double up = 0}) =>
      _tell('scroll', {
        'display': display,
        'x': at.dx,
        'y': at.dy,
        'across': across,
        'up': up,
      });

  void key(int display, KeyEvent event) => _tell('key', {
    'display': display,
    'logical': event.logicalKey.keyId,
    'down': event is! KeyUpEvent,
    'repeat': event is KeyRepeatEvent,
  });

  /// Types [text], for keys that have no place on a keyboard.
  void type(int display, String text) =>
      _tell('type', {'display': display, 'text': text});

  /// One step back in the app, as Android's back gesture.
  void back(int display) => _tell('back', {'display': display});

  /// Leaves the app open on the phone's own screen, and closes [display].
  void toPhone(int display) => _tell('toPhone', {'display': display});

  void close(int display) {
    _shapes.remove(display);
    _tell('close', {'display': display});
  }

  void _tell(String method, Map<String, Object?> what) =>
      unawaited(_channel.invokeMethod<void>(method, what));

  @override
  void dispose() {
    _disposed = true;
    _channel.setMethodCallHandler(null);
    super.dispose();
  }
}
