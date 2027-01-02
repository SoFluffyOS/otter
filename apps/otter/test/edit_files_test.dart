import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:fluffy_local_files/fluffy_local_files.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/platform_notes_io.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_desktop/ui/widgets/note_editor.dart';
import 'package:path/path.dart' as p;

/// Keeps nothing.
class _Forgetful implements PreferencesBackend {
  @override
  Future<Map<String, Object?>> read(Set<String> keys) async => {};

  @override
  Future<void> write(String key, String value) async {}
}

class _Remembers implements PreferencesBackend {
  final data = <String, Object?>{};

  @override
  Future<Map<String, Object?>> read(Set<String> keys) async => {...data};

  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

void main() {
  test('Files opens text in Notes, and the rest elsewhere', () async {
    final temp = Directory.systemTemp.createTempSync('otter_edit_');
    addTearDown(() => temp.deleteSync(recursive: true));
    final source = LocalFileSource(
      id: const SourceId('phone'),
      label: 'This phone',
      rootPath: temp.path,
    );
    final elsewhere = <String>[];
    final model = DesktopViewModel(
      await DesktopStorage.open(_Forgetful()),
      sources: [source],
      noteStore: FolderNotes(p.join(temp.path, 'Notes')),
      openFile: (file) async {
        elsewhere.add(file.entry.name);
        return true;
      },
      filePrograms: (file) => [
        FileProgram(label: 'LibreOffice', open: () async => null),
      ],
    );
    addTearDown(model.dispose);
    model.controller.viewport(const Size(1200, 800));
    model.controller.open(DesktopViewModel.files);

    Future<DesktopFileBrowser> browser() async {
      final window = model.controller.windows.first;
      for (var i = 0; window.surface == null && i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return window.surface!.content as DesktopFileBrowser;
    }

    Future<FileRef> file(String name, List<int> bytes) async {
      final file = File(p.join(temp.path, name))..writeAsBytesSync(bytes);
      return FileRef(source, await source.stat(ResourceId(file.path)));
    }

    List<String> open() => [
      for (final window in model.controller.windows)
        if (window.surface?.content case final NoteEditor editor)
          editor.note.fileName!.value,
    ];
    Future<void> opened(int count) async {
      for (var i = 0; open().length < count && i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(open(), hasLength(count));
    }

    final files = await browser();
    expect(files.onEditCopy, isNull);
    final list = await file('list.md', 'Milk'.codeUnits);
    expect(await files.onOpenFile!(list), isTrue);
    await opened(1);
    // Once more brings its window to the front.
    expect(await files.onOpenFile!(list), isTrue);
    expect(open(), ['list.md']);
    expect(elsewhere, isEmpty);

    // Not text, whatever its name says.
    final broken = await file('broken.txt', [0xff, 0xfe, 0x41]);
    expect(await files.onOpenFile!(broken), isTrue);
    expect(elsewhere, ['broken.txt']);

    List<String> programs(FileRef file) => [
      for (final program in files.programs!(file)) program.label,
    ];
    expect(programs(list), ['Notes', 'LibreOffice']);
    expect(programs(await file('photo.png', [1])), ['LibreOffice']);
    final unknown = await file('Makefile', 'all:\n\ttrue\n'.codeUnits);
    expect(programs(unknown), ['LibreOffice', 'Notes']);
    expect(await files.programs!(unknown).last.open(), isNull);
    await opened(2);
    final binary = await file('data.bin', [0, 1, 2]);
    expect(
      await files.programs!(binary).last.open(),
      startsWith("Notes can't open this file"),
    );
    expect(open(), ['list.md', 'Makefile']);
  });

  test('a window with an unsaved note warns each time saving fails', () async {
    final temp = Directory.systemTemp.createTempSync('otter_edit_');
    addTearDown(() => temp.deleteSync(recursive: true));
    final folder = p.join(temp.path, 'Notes');
    // A file where the folder should be, so nothing can be made in it.
    File(folder).createSync();
    final model = DesktopViewModel(
      await DesktopStorage.open(_Forgetful()),
      noteStore: FolderNotes(folder),
    );
    addTearDown(model.dispose);
    model.controller.viewport(const Size(1200, 800));
    final id = model.controller.open(DesktopViewModel.notes)!;
    for (var i = 0; model.controller.getWindow(id)!.surface == null; i++) {
      expect(i, lessThan(200));
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    final window = model.controller.getWindow(id)!;
    final note = (window.surface!.content as NoteEditor).note;
    bool warned() =>
        model.notifications.find(DesktopViewModel.noteNotice) != null;
    Future<void> close() async {
      model.controller.requestClose(id);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    note.change('Milk');
    await close();
    expect(warned(), isTrue);
    expect(model.controller.getWindow(id), isNotNull);

    // There is room again for a while.
    File(folder).deleteSync();
    expect(await note.flush(), isTrue);
    model.notifications.remove(DesktopViewModel.noteNotice);
    Directory(folder).deleteSync(recursive: true);
    File(folder).createSync();
    note.change('Milk and bread');
    await close();
    expect(warned(), isTrue);
    expect(model.controller.getWindow(id), isNotNull);

    // The person knows, and wants it gone.
    await close();
    expect(model.controller.getWindow(id), isNull);
  });

  test('Notes comes back with the files it had open', () async {
    final temp = Directory.systemTemp.createTempSync('otter_edit_');
    addTearDown(() => temp.deleteSync(recursive: true));
    final folder = p.join(temp.path, 'Notes');
    File(p.join(folder, 'Secret plan.txt'))
      ..createSync(recursive: true)
      ..writeAsStringSync('Secret plan');
    final paths = [
      for (final name in ['one.md', 'two.md'])
        (File(p.join(temp.path, name))..writeAsStringSync(name)).path,
    ];
    final kept = _Remembers();
    Future<DesktopViewModel> begin() async {
      final model = DesktopViewModel(
        await DesktopStorage.open(kept),
        noteStore: FolderNotes(folder),
      );
      model.controller.viewport(const Size(1200, 800));
      model.start();
      return model;
    }

    Future<List<String>> texts(DesktopViewModel model) async {
      final windows = model.controller.windows.where(
        (window) => window.app.id == DesktopViewModel.notes,
      );
      for (var i = 0; windows.any((w) => w.surface == null) && i < 200; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return [
        for (final window in windows)
          (window.surface!.content as NoteEditor).text,
      ];
    }

    final first = await begin();
    await texts(first);
    for (final path in paths) {
      expect(await first.openNote(path), isTrue);
    }
    expect(await texts(first), ['Secret plan', 'one.md', 'two.md']);
    first.keepSession();
    await first.storage.flush();
    first.dispose();
    expect(kept.data.toString(), isNot(contains('Secret')));

    final second = await begin();
    expect(await texts(second), ['Secret plan', 'one.md', 'two.md']);
    // One kept on top is in front, and each still gets its own text back.
    final top = second.controller.windows.firstWhere(
      (window) => window.app.id == DesktopViewModel.notes,
    );
    second.controller.keepOnTop(top.id, on: true);
    expect(await texts(second), ['one.md', 'two.md', 'Secret plan']);
    second.keepSession();
    await second.storage.flush();
    second.dispose();
    final again = await begin();
    expect(await texts(again), ['one.md', 'two.md', 'Secret plan']);
    again.dispose();

    // One that is gone leaves its window to a note.
    File(paths.first).deleteSync();
    final third = await begin();
    expect(await texts(third), ['', 'two.md', 'Secret plan']);
    third.dispose();
  });
}
