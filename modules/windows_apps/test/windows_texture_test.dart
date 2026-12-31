import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_pictures/otter_pictures.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';
import 'package:wayland_server/wayland_server.dart' show Fd;

import 'fakes.dart';

void main() {
  late Directory folder;
  late FakeLink link;
  late WindowsWindow window;
  late FakeTextures textures;

  /// Shared memory for [width] by [height] pixels, with [number] as its
  /// descriptor.
  Fd shared(int number, {int width = 4, int height = 4}) {
    final file = File('${folder.path}/$number')
      ..writeAsBytesSync(List.filled(width * height * 4, number));
    return Fd(file.openSync(), number: number);
  }

  /// Lets everything that's on its way arrive.
  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump();
  }

  Future<void> show(WidgetTester t) async {
    folder = Directory.systemTemp.createTempSync('otter_textures');
    addTearDown(() => folder.deleteSync(recursive: true));
    link = FakeLink();
    textures = FakeTextures();
    window = WindowsWindow(
      5,
      program: r'C:\notepad.exe',
      title: 'Note',
      minimized: false,
      connect: () async => link,
      session: (_) {},
      textures: textures,
    )..resize(400, 300);
    addTearDown(window.markClosed);
    await t.pump();
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              height: 150,
              child: WindowsWindowView(window: window),
            ),
          ),
        ),
      ),
    );
    await settle(t);
    link.take();
  }

  testWidgets('a program draws in a texture, the rows that changed', (t) async {
    await show(t);
    link
      ..say('f 4 4 16 0', [shared(7)])
      ..say('d 1 2 1 1');
    await settle(t);
    final texture = textures.made.single;
    expect((texture.width, texture.height), (4, 4));
    expect(texture.shown, [(7, 0, 4)], reason: 'a new one needs all rows');
    expect(link.take(), ['g']);
    expect(window.picture, isNull, reason: 'nothing goes through Dart');
    expect(t.widget<Texture>(find.byType(Texture)).textureId, texture.id);
    expect(t.getSize(find.byType(Texture)), const Size(2, 2));

    link.say('d 1 2 1 1');
    await settle(t);
    expect(texture.shown.last, (7, 2, 3));
    expect(link.take(), ['g']);

    // Rows that aren't there are left out.
    link.say('d 0 3 4 9');
    await settle(t);
    expect(texture.shown.last, (7, 3, 4));
    expect(textures.made, hasLength(1));
  });

  testWidgets('Windows waits until the picture is shown', (t) async {
    await show(t);
    textures.busy = Completer();
    link
      ..say('f 4 4 16 0', [shared(7)])
      ..say('d 0 0 4 4');
    await settle(t);
    expect(link.take(), isEmpty, reason: 'it would draw over what is read');
    textures.busy!.complete();
    await settle(t);
    expect(link.take(), ['g']);
  });

  testWidgets('another size gets another texture', (t) async {
    await show(t);
    link
      ..say('f 4 4 16 0', [shared(7)])
      ..say('d 0 0 4 4');
    await settle(t);
    final first = textures.made.single;
    link.say('f 8 4 32 0', [shared(8, width: 8)]);
    await settle(t);
    expect(textures.held, {8}, reason: 'the first memory is let go of');
    expect(first.disposed, isFalse, reason: 'it shows till the next one');

    link.say('d 0 1 8 1');
    await settle(t);
    final second = textures.made.last;
    expect(second.shown, [(8, 0, 4)]);
    expect(first.disposed, isTrue);
    expect(t.widget<Texture>(find.byType(Texture)).textureId, second.id);

    // New memory of the same size keeps the texture.
    link
      ..say('f 8 4 32 0', [shared(9, width: 8)])
      ..say('d 0 0 8 4');
    await settle(t);
    expect(textures.made, hasLength(2));
    expect(second.shown.last, (9, 0, 4));
  });

  testWidgets('a picture on its way when the memory changes', (t) async {
    await show(t);
    textures.busy = Completer();
    link
      ..say('f 4 4 16 0', [shared(7)])
      ..say('d 0 0 4 4');
    await settle(t);
    link
      ..say('f 8 4 32 0', [shared(8, width: 8)])
      ..say('d 0 0 8 4');
    await settle(t);
    textures.busy!.complete();
    await settle(t);
    expect(link.take(), ['g', 'g'], reason: 'one for each');
    expect(textures.made.first.disposed, isTrue);
    expect(window.texture, textures.made.last);
  });

  testWidgets('a picture Android took away is shown again', (t) async {
    await show(t);
    link
      ..say('f 4 4 16 0', [shared(7)])
      ..say('d 0 0 4 4');
    await settle(t);
    link.take();
    final texture = textures.made.single..shown.clear();
    texture.onEmptied!();
    await settle(t);
    expect(texture.shown, [(7, 0, 4)]);
    expect(link.take(), isEmpty, reason: 'Windows sent nothing');
  });

  testWidgets('what Android cannot show goes through Dart', (t) async {
    await show(t);
    link
      ..say('f 4 4 16 0', [shared(7)])
      ..say('d 0 0 4 4');
    await settle(t);
    final texture = textures.made.single;
    textures.broken = true;
    link
      ..take()
      ..say('d 0 1 4 1');
    await settle(t);
    expect(window.texture, isNull);
    expect(texture.disposed, isTrue);
    expect(textures.held, isEmpty);
    expect(window.picture!.pixels, List.filled(64, 7), reason: 'all of it');
    expect(link.take(), ['g']);
    expect(find.byType(Texture), findsNothing);

    link.say('d 0 0 4 4');
    await settle(t);
    expect(link.take(), ['g']);
    expect(textures.made, hasLength(1), reason: 'it stays with Dart');
  });

  testWidgets('no texture at all goes through Dart too', (t) async {
    await show(t);
    textures.none = true;
    link
      ..say('f 4 4 16 0', [shared(7)])
      ..say('d 0 0 4 4');
    await settle(t);
    expect(window.picture!.pixels, List.filled(64, 7));
    expect(link.take(), ['g']);
    expect(textures.held, isEmpty);
  });

  testWidgets('a closed window keeps its picture while it shows', (t) async {
    await show(t);
    link
      ..say('f 4 4 16 0', [shared(7)])
      ..say('d 0 0 4 4');
    await settle(t);
    final texture = textures.made.single;
    link.say('e');
    await settle(t);
    expect(window.closed, isTrue);
    expect(textures.held, isEmpty);
    expect(texture.disposed, isFalse, reason: 'the Otter window is closing');
    expect(find.byType(Texture), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    await settle(t);
    expect(texture.disposed, isTrue);
  });

  testWidgets('a window that closes before its first picture', (t) async {
    await show(t);
    textures.busy = Completer();
    link
      ..say('f 4 4 16 0', [shared(7)])
      ..say('d 0 0 4 4');
    await settle(t);
    link.say('e');
    textures.busy!.complete();
    await settle(t);
    expect(textures.made.single.disposed, isTrue);
    expect(textures.held, isEmpty);
    expect(window.texture, isNull);
  });
}

/// Textures that note what they're told to show.
class FakeTextures implements PictureTextures {
  /// The descriptors that weren't let go of.
  final held = <int>{};
  final made = <FakeTexture>[];

  /// Shows nothing until it completes.
  Completer<void>? busy;

  /// Whether showing fails from now on.
  bool broken = false;

  /// Whether there are no textures.
  bool none = false;

  @override
  SharedPixels? open(int descriptor) {
    held.add(descriptor);
    return FakePixels(this, descriptor);
  }

  @override
  Future<PictureTexture?> create(int width, int height) async {
    if (none) return null;
    final texture = FakeTexture(this, made.length + 1, width, height);
    made.add(texture);
    return texture;
  }
}

class FakePixels implements SharedPixels {
  FakePixels(this.owner, this.descriptor);

  final FakeTextures owner;
  final int descriptor;

  @override
  void close() => owner.held.remove(descriptor);
}

class FakeTexture implements PictureTexture {
  FakeTexture(this.owner, this.id, this.width, this.height);

  final FakeTextures owner;

  @override
  final int id;
  @override
  final int width;
  @override
  final int height;
  @override
  void Function()? onEmptied;

  /// The descriptor, first and last row of each picture.
  final shown = <(int, int, int)>[];
  bool disposed = false;

  @override
  Future<bool> show(
    SharedPixels pixels, {
    required int offset,
    required int stride,
    required int top,
    required int bottom,
  }) async {
    assert(!disposed);
    shown.add(((pixels as FakePixels).descriptor, top, bottom));
    await owner.busy?.future;
    return !owner.broken;
  }

  @override
  void dispose() {
    assert(!disposed);
    disposed = true;
  }
}
