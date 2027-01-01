import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

/// Keeps what a player would be asked.
class FakeMedia extends LinuxMedia {
  FakeMedia() : super(fileOf: (_) => null);
  final asked = <String>[];
  DesktopMedia? _now;

  @override
  DesktopMedia? get nowPlaying => _now;
  set nowPlaying(DesktopMedia? now) {
    _now = now;
    notifyListeners();
  }

  @override
  void play() => asked.add('play');

  @override
  void pause() => asked.add('pause');

  @override
  void next() => asked.add('next');
}

void main() {
  testWidgets('what Linux programs play shows over the notifications, and '
      'the keyboard\'s keys reach it', (t) async {
    final media = FakeMedia();
    addTearDown(media.dispose);
    await t.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      OtterApp(storage: DesktopStorage.temporary(), linuxMedia: media),
    );
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel(RegExp('^Notifications')).first);
    await t.pumpAndSettle();
    expect(find.text('Morning'), findsNothing);
    await t.sendKeyEvent(LogicalKeyboardKey.mediaPlayPause);
    expect(media.asked, isEmpty, reason: 'nothing plays');

    DesktopMedia song({required bool playing}) => DesktopMedia(
      app: const AppId('linux-media:Music'),
      appName: 'Music',
      title: 'Morning',
      playing: playing,
      commands: MediaCommand.values.toSet(),
    );
    media.nowPlaying = song(playing: true);
    await t.pump();
    expect(find.text('Morning'), findsOneWidget);
    expect(find.text('Music'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Next'));
    expect(media.asked, ['next']);

    media.asked.clear();
    expect(
      await t.sendKeyEvent(LogicalKeyboardKey.mediaPlayPause),
      isTrue,
      reason: 'the phone\'s own player doesn\'t get it too',
    );
    media.nowPlaying = song(playing: false);
    await t.sendKeyEvent(LogicalKeyboardKey.mediaPlayPause);
    await t.sendKeyEvent(LogicalKeyboardKey.mediaTrackNext);
    expect(media.asked, ['pause', 'play', 'next']);

    await t.pumpWidget(const SizedBox());
    await t.sendKeyEvent(LogicalKeyboardKey.mediaPlayPause);
    expect(media.asked, hasLength(3));
  });
}
