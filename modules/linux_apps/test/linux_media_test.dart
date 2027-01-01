// Debian runs on Android and Linux, and Windows has no such sockets.
@TestOn('!windows')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dbus/dbus.dart';
import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

const _player = 'org.mpris.MediaPlayer2.Player';

/// A program that plays, as others see it on the bus.
class FakePlayer extends DBusObject {
  FakePlayer(this.about) : super(DBusObjectPath('/org/mpris/MediaPlayer2'));

  /// What it says of itself. Null for one that says nothing.
  final Map<String, DBusValue>? about;
  final asked = <String>[];
  Map<String, DBusValue> now = {};
  int reads = 0;

  static Map<String, DBusValue> playing(
    String title, {
    String status = 'Playing',
    String? cover,
  }) => {
    'PlaybackStatus': DBusString(status),
    'Position': const DBusInt64(61000000),
    for (final can in const ['CanPlay', 'CanPause', 'CanGoNext', 'CanSeek'])
      can: const DBusBoolean(true),
    'CanGoPrevious': const DBusBoolean(false),
    'Metadata': DBusDict.stringVariant({
      'mpris:trackid': DBusObjectPath('/track/1'),
      'mpris:length': const DBusUint64(180000000),
      'xesam:title': DBusString(title),
      'xesam:artist': DBusArray.string(const ['Lan', 'Minh']),
      if (cover != null) 'mpris:artUrl': DBusString(cover),
    }),
  };

  Future<void> change(Map<String, DBusValue> to) {
    now = to;
    return emitPropertiesChanged(
      _player,
      changedProperties: {'PlaybackStatus': ?to['PlaybackStatus']},
    );
  }

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async {
    if (interface == _player) {
      reads++;
      return DBusGetAllPropertiesResponse(now);
    }
    return switch (about) {
      final about? => DBusGetAllPropertiesResponse(about),
      null => DBusMethodErrorResponse.unknownInterface(),
    };
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    asked.add([call.name, ...call.values.map((v) => v.toNative())].join(' '));
    return DBusMethodSuccessResponse();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late DBusServer bus;
  late DBusAddress address;
  late LinuxMedia media;
  final time = DateTime(2027);

  setUp(() async {
    // A short path: a socket's can't be long.
    dir = Directory('/tmp').createTempSync('ob');
    bus = DBusServer();
    address = await bus.listenAddress(
      DBusAddress.unix(path: '${dir.path}/bus'),
    );
    media = LinuxMedia(
      fileOf: (path) => path == '/' ? null : '${dir.path}$path',
      appNamed: ({entry, required name}) =>
          entry == 'org.example.Music' ? const AppId('linux:music') : null,
      clock: () => time,
    );
  });

  tearDown(() async {
    media.dispose();
    await bus.close();
    dir.deleteSync(recursive: true);
  });

  /// A player that's on the bus under [name].
  Future<(FakePlayer, DBusClient)> player(
    String name, {
    Map<String, DBusValue> now = const {},
    Map<String, DBusValue>? about,
  }) async {
    final client = DBusClient(address, authClient: DBusAuthClient(uid: '0'));
    addTearDown(client.close);
    final object = FakePlayer(about)..now = now;
    await client.registerObject(object);
    await client.requestName('org.mpris.MediaPlayer2.$name');
    return (object, client);
  }

  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done(), isTrue);
  }

  test('what a program plays shows, with what it can do', () async {
    final (music, client) = await player(
      'music.instance7',
      about: const {
        'Identity': DBusString('Music'),
        'DesktopEntry': DBusString('org.example.Music'),
      },
      now: FakePlayer.playing('Morning'),
    );
    await media.connect('${dir.path}/bus');
    await until(() => media.nowPlaying != null);
    final now = media.nowPlaying!;
    expect((now.app, now.appName), (const AppId('linux:music'), 'Music'));
    expect((now.title, now.artist), ('Morning', 'Lan, Minh'));
    expect(now.playing, isTrue);
    expect(now.position, const Duration(seconds: 61));
    expect(now.positionAt, time);
    expect(now.duration, const Duration(minutes: 3));
    expect(now.commands, {
      MediaCommand.play,
      MediaCommand.pause,
      MediaCommand.next,
      MediaCommand.seek,
    });

    media
      ..pause()
      ..next()
      ..seek(const Duration(seconds: 90));
    await until(() => music.asked.length == 3);
    final track = DBusObjectPath('/track/1');
    expect(music.asked, ['Pause', 'Next', 'SetPosition $track 90000000']);

    await music.change(FakePlayer.playing('Evening', status: 'Paused'));
    await until(() => media.nowPlaying?.title == 'Evening');
    expect(media.nowPlaying!.playing, isFalse);

    await music.change(FakePlayer.playing('Evening', status: 'Stopped'));
    await until(() => media.nowPlaying == null);

    await music.change(FakePlayer.playing('Night'));
    await until(() => media.nowPlaying != null);
    await client.close();
    await until(() => media.nowPlaying == null);
  });

  test('the one that started last shows, before those that wait', () async {
    await media.connect('${dir.path}/bus');
    final (first, _) = await player('one', now: FakePlayer.playing('1'));
    await until(() => media.nowPlaying?.title == '1');
    expect(media.nowPlaying!.app, const AppId('linux-media:one'));
    expect(media.nowPlaying!.appName, 'one');
    final (second, _) = await player('two', now: FakePlayer.playing('2'));
    await until(() => media.nowPlaying?.title == '2');
    await first.change(FakePlayer.playing('1b'));
    await second.change(FakePlayer.playing('2', status: 'Paused'));
    await until(() => media.nowPlaying?.title == '1b');
    await first.change(FakePlayer.playing('1b', status: 'Paused'));
    await until(() => !media.nowPlaying!.playing);
    await second.change(FakePlayer.playing('2'));
    await until(() => media.nowPlaying?.title == '2');

    // It would show what one of them plays twice.
    await player('playerctld', now: FakePlayer.playing('3'));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(media.nowPlaying!.title, '2');

    await media.disconnect();
    expect(media.nowPlaying, isNull);
  });

  test('covers are files in Debian, made small', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xff3366ff), .src);
    final image = await recorder.endRecording().toImage(1024, 512);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('${dir.path}/a cover.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());
    File('${dir.path}/text').writeAsStringSync('not a picture');
    await media.connect('${dir.path}/bus');
    final (music, _) = await player(
      'music',
      now: FakePlayer.playing('1', cover: 'file:///a%20cover.png'),
    );
    await until(() => media.nowPlaying != null);
    final codec = await ui.instantiateImageCodec(media.nowPlaying!.artwork!);
    final shown = (await codec.getNextFrame()).image;
    expect((shown.width, shown.height), (256, 128));

    await music.change(
      FakePlayer.playing(
        'held',
        cover:
            'data:image/png;base64,${base64.encode(bytes.buffer.asUint8List())}',
      ),
    );
    await until(() => media.nowPlaying!.title == 'held');
    expect(media.nowPlaying!.artwork, isNotEmpty);

    for (final (i, cover) in const [
      'data:image/png;base64,AAAA',
      'data:',
      'https://example.org/cover.png',
      'file:///text',
      'file:///missing',
      'file:///',
      '%',
    ].indexed) {
      await music.change(FakePlayer.playing('no $i', cover: cover));
      await until(() => media.nowPlaying!.title == 'no $i');
      expect(media.nowPlaying!.artwork, isNull, reason: cover);
    }
  });

  test('a player in a loop is read at a walking pace', () async {
    await media.connect('${dir.path}/bus');
    final (music, _) = await player('music', now: FakePlayer.playing('0'));
    await until(() => media.nowPlaying != null);
    music.reads = 0;
    for (var i = 1; i <= 100; i++) {
      await music.change(FakePlayer.playing('$i'));
    }
    await until(() => media.nowPlaying!.title == '100');
    expect(music.reads, lessThan(10));
  });

  test('odd players do no harm', () async {
    await media.connect('${dir.path}/bus');
    await player('empty');
    await player('bare', now: const {'PlaybackStatus': DBusString('Paused')});
    await player(
      'odd',
      now: {
        'PlaybackStatus': const DBusString('Playing'),
        'Position': const DBusString('soon'),
        'Metadata': DBusDict.stringVariant(const {
          'xesam:title': DBusInt32(1),
          'xesam:artist': DBusInt32(1),
          'xesam:url': DBusString('file:///root/Music/Old%20song.ogg'),
          'mpris:length': DBusInt64(-1),
          'mpris:trackid': DBusString('not a path'),
        }),
      },
    );
    await until(() => media.nowPlaying != null);
    final now = media.nowPlaying!;
    expect((now.title, now.artist), ('Old song.ogg', null));
    expect((now.position, now.duration), (null, null));
    expect(now.commands, isEmpty);
  });
}
