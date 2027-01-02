import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

void main() {
  const channel = MethodChannel('dev.sofluffy.otter/volume');

  /// A phone with 15 steps, which plays no louder than [limit].
  ({
    List<String> calls,
    Future<void> Function(int level) press,
    Future<void> Function() plugIn,
  })
  phone(WidgetTester t, {int limit = 15, bool fixed = false}) {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final messenger = t.binding.defaultBinaryMessenger;
    final calls = <String>[];
    var level = 6;
    var muted = false, choice = false;
    Map<String, Object>? read() => fixed
        ? null
        : {
            'level': muted ? 0 : level,
            'most': 15,
            'muted': muted,
            'choice': choice,
          };
    Future<void> tell() => messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall('changed', read())),
      null,
    );
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'read') calls.add('${call.method} ${call.arguments}');
      switch (call.method) {
        case 'choose':
          return true;
        case 'set':
          level = (call.arguments as int).clamp(0, limit);
          muted = false;
        case 'mute':
          muted = call.arguments as bool;
      }
      return read();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    return (
      calls: calls,
      press: (to) {
        level = to;
        return tell();
      },
      plugIn: () {
        choice = true;
        return tell();
      },
    );
  }

  testWidgets('the slider moves freely between the steps of the phone', (
    t,
  ) async {
    final (:calls, :press, plugIn: _) = phone(t);
    final volume = (await PlatformVolume.forPlatform())!;
    expect(volume.volume, 6 / 15);

    // Many moves at once: the phone gets the first and the last.
    for (final at in [.5, .6, .7, .81]) {
      volume.setVolume(at);
    }
    expect(volume.volume, .81);
    await t.pump();
    expect(calls, ['set 8', 'set 12']);
    expect(volume.volume, .81);

    // Another place on the same step is nothing to tell.
    volume.setVolume(.8);
    await t.pump();
    expect(calls, hasLength(2));

    // The phone's own buttons move it.
    await press(13);
    expect(volume.volume, 13 / 15);
    volume.dispose();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the notification panel has the slider', (t) async {
    final (:calls, press: _, plugIn: _) = phone(t);
    final volume = await PlatformVolume.forPlatform();
    debugDefaultTargetPlatformOverride = null;
    await t.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      OtterApp(storage: DesktopStorage.temporary(), volume: volume),
    );
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel(RegExp('^Notifications')).first);
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Mute'));
    final slider = find.descendant(
      of: find.byKey(const ValueKey('sound')),
      matching: find.byType(FluffySlider),
    );
    await t.pump();
    expect(t.widget<FluffySlider>(slider).value, 0);
    await t.tapAt(t.getCenter(slider));
    await t.pump();
    expect(calls, ['mute true', anyOf('set 7', 'set 8')]);
  });

  testWidgets('muted and back, it is as loud as it was', (t) async {
    final (:calls, press: _, plugIn: _) = phone(t);
    final volume = (await PlatformVolume.forPlatform())!;
    volume.setMuted(true);
    await t.pump();
    expect(volume.muted, isTrue);
    expect(volume.volume, 0);
    volume.setMuted(false);
    await t.pump();
    expect(volume.muted, isFalse);
    expect(volume.volume, 6 / 15);

    // The slider turns it on as well.
    volume.setMuted(true);
    await t.pump();
    volume.setVolume(.4);
    await t.pump();
    expect(volume.muted, isFalse);
    expect(calls, ['mute true', 'mute false', 'mute true', 'set 6']);
    volume.dispose();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the slider goes back when the phone plays no louder', (t) async {
    phone(t, limit: 10);
    final volume = (await PlatformVolume.forPlatform())!;
    volume.setVolume(1);
    await t.pump();
    expect(volume.volume, 10 / 15);
    volume.dispose();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('with headphones or a monitor, Android\'s list opens', (t) async {
    final (:calls, press: _, :plugIn) = phone(t);
    final volume = (await PlatformVolume.forPlatform())!;
    expect(volume.chooseOutput, isNull);
    await plugIn();
    volume.chooseOutput!();
    await t.pump();
    expect(calls, ['choose null']);
    volume.dispose();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a device whose volume is fixed shows none', (t) async {
    phone(t, fixed: true);
    expect(await PlatformVolume.forPlatform(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });
}
