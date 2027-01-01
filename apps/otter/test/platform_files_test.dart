import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:fluffy_local_files/fluffy_local_files.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/platform_files_io.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a drive without a name is named in the language on screen', (
    t,
  ) async {
    const disk = (
      path: r'C:\',
      label: 'Local disk (C:)',
      kind: SourceKind.device,
      unnamed: DriveType.disk,
      letter: 'C',
    );
    const named = (
      path: r'D:\',
      label: 'Backup (D:)',
      kind: SourceKind.removable,
      unnamed: null,
      letter: 'D',
    );
    for (final (language, expected) in [
      ('vi', 'Ổ đĩa cục bộ (C:)'),
      ('en', 'Local disk (C:)'),
    ]) {
      await t.pumpWidget(
        DesktopApp(language: language, home: const SizedBox()),
      );
      await t.pumpAndSettle();
      expect(volumeName(disk), expected);
      expect(volumeName(named), 'Backup (D:)', reason: 'its own name stays');
    }
  });

  const channel = MethodChannel('dev.sofluffy.otter/files');
  late Directory temp;
  late List<MethodCall> calls;
  late Map<String, Object?> storage;
  late Map<String, bool> answers;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('otter_files_');
    Directory(p.join(temp.path, 'phone', 'Download'))
        .createSync(recursive: true);
    Directory(p.join(temp.path, 'card')).createSync();
    calls = [];
    answers = {};
    storage = {
      'app': p.join(temp.path, 'app'),
      'phone': p.join(temp.path, 'phone'),
      'phoneTrash': p.join(temp.path, 'phone', 'Android', 'media', 'Trash'),
      'granted': false,
      'volumes': [
        {
          'id': '1A2B-3C4D',
          'label': 'SD card',
          'path': p.join(temp.path, 'card'),
        },
      ],
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'storage' => storage,
            'open' || 'share' => answers[call.method] ?? true,
            'picture' => Uint8List.fromList([1, 2, 3]),
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    temp.deleteSync(recursive: true);
  });

  test(
    'phone storage waits for All files access and then shows its cards',
    () async {
      final files = await AndroidFiles.load();
      final workspace = FileWorkspace(sources: files.sources);
      addTearDown(workspace.dispose);
      files.attach(workspace);
      await pumpEventQueue();

      // Otter's own folder works at once; the rest of the phone asks first.
      final otter = workspace.sources.firstWhere((s) => s.id.value == 'otter');
      expect(workspace.status(otter.id).ready, isTrue);
      final phone = workspace.status(AndroidFiles.phoneId);
      expect(phone.state, SourceState.needsAccess);
      expect(phone.fixLabel, 'Allow access');
      expect(workspace.sources, hasLength(2));
      phone.fix!();
      expect(calls.last.method, 'requestAccess');
      // Debian can have what Files shows.
      List<String> names() => [for (final f in files.folders.folders) f.name];
      expect(names(), ['Otter']);
      expect(files.folders.allowAccess, isNotNull);

      // Back from system settings with access allowed.
      storage['granted'] = true;
      await files.recheck();
      expect(workspace.status(AndroidFiles.phoneId).ready, isTrue);
      final shared = workspace.sources.firstWhere(
        (s) => s.id == AndroidFiles.phoneId,
      );
      expect(shared.places.map((place) => place.label), ['Download']);
      final card = workspace.sources.last;
      expect(card.label, 'SD card');
      expect(card.kind, SourceKind.removable);
      expect(names(), ['Download', 'Phone', 'Otter', 'SD card']);
      expect(files.folders.folders.first.labelOf(), 'Downloads');
      expect(files.folders.allowAccess, isNull);

      // A card that is taken out leaves Files.
      storage['volumes'] = const <Object?>[];
      await files.recheck();
      expect(workspace.sources.map((s) => s.label), ['This phone', 'Otter']);
    },
  );

  test(
    'text stays in Otter; other files go to the app the phone picks',
    () async {
      final files = await AndroidFiles.load();
      final otter = files.sources.last;
      FileRef ref(String name) => FileRef(
        otter,
        FileEntry(
          id: ResourceId(p.join(temp.path, name)),
          name: name,
          folder: false,
        ),
      );
      expect(await files.open(ref('notes.txt')), isFalse);
      expect(calls.where((call) => call.method == 'open'), isEmpty);
      expect(await files.open(ref('photo.jpg')), isTrue);
      expect(calls.last.arguments, {'path': p.join(temp.path, 'photo.jpg')});
    },
  );

  testWidgets('any file goes to an Android app, and several are shared', (
    t,
  ) async {
    await t.pumpWidget(const DesktopApp(language: 'en', home: SizedBox()));
    final files = (await t.runAsync(AndroidFiles.load))!;
    FileRef ref(String name) => FileRef(
      files.sources.last,
      FileEntry(id: ResourceId('/$name'), name: name, folder: false),
    );
    // Text too, which a double click opens in Otter.
    final program = files.programsFor(ref('notes.txt')).single;
    expect(program.label, 'Android app…');
    expect(await program.open(), isNull);
    expect(calls.last.method, 'open');
    expect(calls.last.arguments, {'path': '/notes.txt'});

    final shared = [ref('a.jpg'), ref('b.pdf')];
    answers['share'] = true;
    expect(await files.share(shared), isNull);
    expect(calls.last.arguments, {
      'paths': ['/a.jpg', '/b.pdf'],
    });
    answers
      ..['share'] = false
      ..['open'] = false;
    expect(await files.share(shared), "Android couldn't share these files");
    expect(await program.open(), 'No app on your phone opens this file');
  });

  test('Android makes the pictures Flutter can not', () async {
    storage['granted'] = true;
    final files = await AndroidFiles.load();
    final workspace = FileWorkspace(sources: files.sources);
    addTearDown(workspace.dispose);
    files.attach(workspace);
    await pumpEventQueue();
    expect(workspace.sources, hasLength(3));
    bool has(FileSource source, String name) => source.pictures!.has(
      FileEntry(id: ResourceId('/$name'), name: name, folder: false),
    );
    for (final source in workspace.sources) {
      for (final name in ['a.mp4', 'a.MP3', 'a.heic', 'a.pdf', 'a.apk']) {
        expect(has(source, name), isTrue, reason: name);
      }
      for (final name in ['a.jpg', 'a.txt', 'a.zip', 'a.exe']) {
        expect(has(source, name), isFalse, reason: name);
      }
    }
    final pictures = workspace.sources.first.pictures!;
    expect(await pictures.picture(const ResourceId('/a.mp4'), 96), [1, 2, 3]);
    expect(calls.last.method, 'picture');
    expect(calls.last.arguments, {'path': '/a.mp4', 'side': 96});
  });

  test('on a computer, Files shows home with its folders and every drive', () {
    final files = DesktopFiles.load();
    expect(files, isNotNull);
    final workspace = FileWorkspace(sources: files!.sources);
    addTearDown(workspace.dispose);
    files.attach(workspace);
    final home = workspace.sources.first;
    expect(home.label, 'Home');
    expect(home.can(FileCapability.write), isTrue);
    if (Platform.isWindows) {
      final system = Platform.environment['SystemDrive'] ?? 'C:';
      expect(
        workspace.sources.map((source) => source.label),
        contains(endsWith('($system)')),
      );
    }
  });
}
