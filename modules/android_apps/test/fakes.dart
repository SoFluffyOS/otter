import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_android_apps/otter_android_apps.dart';

const clock = 'com.example.clock/.Main', maps = 'com.example.maps/.Main';

/// Android's side of the line: answers Otter and keeps what it asked.
class FakeHelper {
  FakeHelper({
    this.connected = true,
    this.supported = true,
    this.shizuku = 'missing',
  }) {
    _messenger.setMockMethodCallHandler(_channel, _answer);
    addTearDown(() => _messenger.setMockMethodCallHandler(_channel, null));
  }

  static const _channel = MethodChannel(AndroidLink.channelName);
  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  bool connected, supported;

  /// Whether this Android can leave the keyboard to Otter.
  bool canBeAlone = true;
  final String shizuku;

  /// Whether Android opens apps.
  bool opens = true;

  /// The apps on the phone.
  final installed = {maps: 'maps', clock: 'Clock'};
  int _display = 6;
  final calls = <MethodCall>[];

  /// What was asked since the last look, without reading apps.
  List<String> take() {
    final names = [
      for (final call in calls)
        if (call.method != 'state' && call.method != 'list') call.method,
    ];
    calls.clear();
    return names;
  }

  Future<Object?> _answer(MethodCall call) async {
    calls.add(call);
    return switch (call.method) {
      'state' => {
        'supported': supported,
        'connected': connected,
        'alone': canBeAlone,
        'package': 'dev.example.otter',
        'shizuku': shizuku,
      },
      'list' => [
        for (final MapEntry(:key, :value) in installed.entries)
          {'id': key, 'name': value},
      ],
      'launch' => installed.containsKey((call.arguments as Map)['app']),
      'open' when opens => {'display': ++_display, 'texture': 40 + _display},
      _ => null,
    };
  }

  /// Android tells Otter something.
  Future<void> tell(String method, Object? what) =>
      _messenger.handlePlatformMessage(
        AndroidLink.channelName,
        const StandardMethodCodec().encodeMethodCall(MethodCall(method, what)),
        (_) {},
      );
}
