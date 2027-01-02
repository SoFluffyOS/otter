import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/platform_notes_io.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late FolderNotes store;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('otter_notes_');
    store = FolderNotes(p.join(temp.path, 'Notes'));
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Map<String, String> files() => {
    if (Directory(store.path).existsSync())
      for (final file in Directory(store.path).listSync().whereType<File>())
        p.basename(file.path): file.readAsStringSync(),
  };
  File file(String name) => File(p.join(store.path, name));
  Future<void> write(KeptNote note, String text) async {
    note.change(text);
    expect(await note.flush(), isTrue);
  }

  test('a note has a file once something is written', () async {
    final note = store.create();
    expect(await note.flush(), isTrue);
    expect(Directory(store.path).existsSync(), isFalse);
    await write(note, 'Milk\nEggs');
    expect(files(), {'Milk.txt': 'Milk\nEggs'});
    await note.close();
    expect(store.recent().single.title, 'Milk');
    final again = (await store.open(store.recent().single.id))!;
    expect(again.text, 'Milk\nEggs');
    await again.close();
    expect(files(), {'Milk.txt': 'Milk\nEggs'});
  });

  test('typing is written by itself', () async {
    final quick = FolderNotes(
      store.path,
      pause: const Duration(milliseconds: 5),
    );
    final note = quick.create();
    addTearDown(note.close);
    note
      ..change('M')
      ..change('Milk');
    // Its name is taken a moment before the text is in it, and a file beside
    // it comes and goes meanwhile.
    bool saved() {
      try {
        return file('Milk.txt').readAsStringSync() == 'Milk';
      } on FileSystemException {
        return false;
      }
    }

    for (var i = 0; i < 200 && !saved(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(files(), {'Milk.txt': 'Milk'});
  });

  test('its name follows the first line, beside others of that name', () async {
    final first = store.create(), second = store.create();
    await write(first, 'Milk');
    await write(second, 'Milk');
    expect(files().keys, unorderedEquals(['Milk.txt', 'Milk 2.txt']));
    await write(second, 'Milk\nagain');
    expect(files()['Milk 2.txt'], 'Milk\nagain');
    await write(second, 'milk');
    expect(files().values, unorderedEquals(['Milk', 'milk']));
    await write(second, 'Bread');
    expect(files(), {'Milk.txt': 'Milk', 'Bread.txt': 'Bread'});
    await write(second, 'bread');
    expect(files(), {'Milk.txt': 'Milk', 'bread.txt': 'bread'});
    await first.close();
    await second.close();
  });

  test('a name the person gave stays', () async {
    file('Shopping.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('Milk');
    final note = (await store.open(file('Shopping.txt').path))!;
    await write(note, 'Bread');
    expect(files(), {'Shopping.txt': 'Bread'});
    await note.close();
  });

  test("others' changes are never overwritten", () async {
    final note = store.create();
    await write(note, 'Milk');
    // As the desktop on a monitor may do with the same note.
    file('Milk.txt').writeAsStringSync('Milk\nfrom elsewhere');
    await write(note, 'Milk\nfrom here');
    expect(files(), {
      'Milk.txt': 'Milk\nfrom elsewhere',
      'Milk 2.txt': 'Milk\nfrom here',
    });

    // Deleted in Files: it stays away until something is typed.
    file('Milk 2.txt').deleteSync();
    expect(await note.flush(), isTrue);
    expect(files().keys, ['Milk.txt']);
    await write(note, 'Milk\nafter all');
    expect(files()['Milk 2.txt'], 'Milk\nafter all');
    await note.close();
  });

  group('what another program writes', () {
    /// What [note] hears of, until [count] texts came.
    Future<List<String>> heard(KeptNote note, void Function() write) async {
      final texts = <String>[];
      final sub = note.elsewhere.listen(texts.add);
      addTearDown(sub.cancel);
      // macOS starts to watch a moment later.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      write();
      for (var i = 0; i < 100 && texts.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await sub.cancel();
      return texts;
    }

    test('shows, and typing goes on in the same file', () async {
      file('list.sh')
        ..createSync(recursive: true)
        ..writeAsStringSync('One\n');
      final note = (await store.open(file('list.sh').path))!;
      expect(
        await heard(note, () {
          file('list.sh').writeAsStringSync('One\r\nTwo\r\n');
        }),
        ['One\nTwo\n'],
      );
      await write(note, 'One\nTwo\nThree\n');
      expect(files(), {'list.sh': 'One\r\nTwo\r\nThree\r\n'});

      // As editors do that write a new file and put it in place.
      expect(
        await heard(note, () {
          file('new').writeAsStringSync('Four');
          file('new').renameSync(file('list.sh').path);
        }),
        ['Four'],
      );
      await note.close();
      expect(files(), {'list.sh': 'Four'});
    });

    test('waits beside what is typed and not written yet', () async {
      final note = store.create();
      await write(note, 'Milk');
      expect(
        await heard(note, () {
          note.change('Milk\nfrom here');
          file('Milk.txt').writeAsStringSync('Milk\nfrom elsewhere');
        }).timeout(const Duration(seconds: 5)),
        isEmpty,
      );
      await note.close();
      expect(files(), {
        'Milk.txt': 'Milk\nfrom elsewhere',
        'Milk 2.txt': 'Milk\nfrom here',
      });
    });
  });

  test('an emptied note leaves no file', () async {
    final note = store.create();
    await write(note, 'Milk');
    await write(note, '');
    expect(files(), {'Milk.txt': ''});
    await note.close();
    expect(files(), isEmpty);
  });

  test("Windows' line ends stay, and what isn't text doesn't open", () async {
    file('Note.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('One\r\nTwo');
    final note = (await store.open(file('Note.txt').path))!;
    expect(note.text, 'One\nTwo');
    await write(note, 'One\nTwo\nThree');
    expect(file('One.txt').existsSync(), isFalse, reason: 'has its own name');
    expect(file('Note.txt').readAsStringSync(), 'One\r\nTwo\r\nThree');
    await note.close();

    file('Broken.txt').writeAsBytesSync([0xff, 0xfe, 0x41]);
    expect(await store.open(file('Broken.txt').path), isNull);
    expect(await store.open(file('Gone.txt').path), isNull);
  });

  group('a file that is no note', () {
    late File list;
    setUp(() => list = File(p.join(temp.path, 'list.sh')));
    Future<KeptNote> open() async => (await store.open(list.path))!;

    test('is written where it is, and stays what it was', () async {
      list.writeAsBytesSync([0xef, 0xbb, 0xbf, ...'One\r\nTwo\r\n'.codeUnits]);
      if (!Platform.isWindows) Process.runSync('chmod', ['755', list.path]);
      final link = Link(p.join(temp.path, 'link.sh'));
      if (!Platform.isWindows) link.createSync(list.path);

      final note = (await store.open(
        Platform.isWindows ? list.path : link.path,
      ))!;
      expect(note.text, 'One\nTwo\n');
      expect(note.fileName!.value, Platform.isWindows ? 'list.sh' : 'link.sh');
      await write(note, 'Another first line\nTwo\n');
      await write(note, 'Ô\n');
      await note.close();

      expect(list.readAsBytesSync(), [
        ...[0xef, 0xbb, 0xbf, 0xc3, 0x94],
        ...'\r\n'.codeUnits,
      ]);
      if (!Platform.isWindows) {
        expect(list.statSync().modeString(), 'rwxr-xr-x');
        expect(link.targetSync(), list.path);
        link.deleteSync();
      }
      expect(
        [for (final file in temp.listSync()) p.basename(file.path)],
        ['list.sh'],
      );
    });

    test('stays when it is emptied', () async {
      list.writeAsStringSync('One');
      final note = await open();
      await write(note, '');
      await note.close();
      expect(list.readAsStringSync(), '');
    });

    test("leaves others' changes, and goes beside them", () async {
      list.writeAsStringSync('One');
      final note = await open();
      list.writeAsStringSync('One, from elsewhere');
      await write(note, 'One, from here');
      expect(list.readAsStringSync(), 'One, from elsewhere');
      expect(note.fileName!.value, 'list 2.sh');
      expect(File(note.id!).readAsStringSync(), 'One, from here');
      await write(note, 'One, still from here');
      expect(File(note.id!).readAsStringSync(), 'One, still from here');
      await note.close();
    });

    test('opens only as text of a size to edit', () async {
      list.writeAsBytesSync([0x41, 0, 0x42]);
      expect(await store.open(list.path), isNull);
      list.writeAsStringSync('x' * (512 * 1024 + 1));
      expect(await store.open(list.path), isNull);
    });
  });

  test('says when it can\'t write, and writes later', () async {
    // A file where the folder should be, so nothing can be made in it.
    File(store.path).createSync();
    final note = store.create();
    note.change('Milk');
    expect(await note.flush(), isFalse);
    expect(note.kept.value, isFalse);
    File(store.path).deleteSync();
    expect(await note.flush(), isTrue);
    expect(note.kept.value, isTrue);
    expect(files(), {'Milk.txt': 'Milk'});
    await note.close();
  });

  test('the last changed is first, and only text files are notes', () {
    for (final (name, day) in [
      ('Old.txt', 1),
      ('New.txt', 3),
      ('Middle.TXT', 2),
      ('Picture.png', 4),
      ('.hidden.txt', 5),
    ]) {
      file(name)
        ..createSync(recursive: true)
        ..setLastModifiedSync(DateTime(2026, 1, day));
    }
    expect(
      [for (final note in store.recent()) note.title],
      ['New', 'Middle', 'Old'],
    );
    expect(store.isNote(file('New.txt').path), isTrue);
    expect(store.isNote(p.join(temp.path, 'New.txt')), isFalse);
  });
}
