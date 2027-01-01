import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/services/desktop_entries.dart';

void main() {
  group('a desktop entry', () {
    test('gives the name, its translations, the command and the class', () {
      final entry = parseDesktopEntry('org.example.Draw', '''
# A comment
[Desktop Entry]
Type=Application
Name=Draw
Name[vi]=Vẽ
Name[pt_BR.UTF-8]=Desenhar
GenericName=Painting
GenericName[vi]=Vẽ tranh
Exec=draw --new-window %U
Icon=draw
StartupWMClass=Draw-App
Keywords=paint;picture editor;
Keywords[de]=malen;

[Desktop Action new]
Name=New picture
Exec=draw --picture
''', findIcon: (icon) => '/icons/$icon.png')!;
      expect(entry.id, 'org.example.Draw');
      expect(entry.name, 'Draw');
      expect(entry.nameIn(const Locale('vi')), 'Vẽ');
      expect(entry.nameIn(const Locale('pt', 'BR')), 'Desenhar');
      expect(entry.nameIn(const Locale('fr')), 'Draw');
      expect(entry.command, 'draw --new-window');
      const found = ['Draw', 'draw', 'Draw', 'Painting'];
      const words = ['paint', 'picture editor'];
      expect(entry.keywordsIn(const Locale('en')), [...found, ...words]);
      expect(entry.keywordsIn(const Locale('vi')), [
        ...found,
        ...words,
        'Vẽ tranh',
      ]);
      expect(entry.icon, '/icons/draw.png');
      expect(entry.owns('org.example.Draw'), isTrue);
      expect(entry.owns('draw-app'), isTrue, reason: 'StartupWMClass');
      expect(entry.owns('draw'), isFalse);
      expect(entry.owns(''), isFalse);
    });

    test('says what files it opens, and how', () {
      DesktopEntry entry(String exec) => parseDesktopEntry(
        'x',
        '[Desktop Entry]\nType=Application\nName=X\nExec=$exec\n'
            'MimeType=image/png;image/svg+xml;\n',
      )!;
      expect(entry('x').types, ['image/png', 'image/svg+xml']);
      String command(String exec) => entry(exec).commandFor("/a b/it's.png");
      const file = r"'/a b/it'\''s.png'";
      expect(command('inkscape %F'), 'inkscape $file');
      expect(
        command('office --writer "%U" --new'),
        'office --writer $file --new',
      );
      expect(command('see'), 'see $file', reason: 'at the end without a place');
      expect(command('app -n %c %u'), 'app -n $file');
      expect(
        command('/usr/bin/vlc --started-from-file %U'),
        startsWith('vlc '),
      );
    });

    test('leaves out field codes and keeps the rest of the command', () {
      String command(String exec) => parseDesktopEntry(
        'x',
        '[Desktop Entry]\nType=Application\nName=X\nExec=$exec\n',
      )!.command;
      expect(command('foot'), 'foot');
      expect(command('gimp-3.0 %F'), 'gimp-3.0');
      expect(command('app "%u" --flag'), 'app --flag');
      expect(command('sh -c "echo 100%%"'), 'sh -c "echo 100%"');
      expect(command(r'say hello\sthere'), 'say hello there');
    });

    for (final (why, extra) in [
      ('hidden from menus', 'NoDisplay=true'),
      ('only for other desktops', 'OnlyShowIn=GNOME;'),
    ]) {
      test('is kept unlisted when $why, to name its windows', () {
        final entry = parseDesktopEntry(
          'x',
          '[Desktop Entry]\nType=Application\nName=X\nExec=x\n$extra\n',
        )!;
        expect(entry.listed, isFalse);
      });
    }

    for (final (why, extra) in [
      ('deleted', 'Hidden=true'),
      ('run in a terminal', 'Terminal=true'),
      ('not an application', 'Type=Link'),
    ]) {
      test('is left out when $why', () {
        expect(
          parseDesktopEntry(
            'x',
            '[Desktop Entry]\nType=Application\nName=X\nExec=x\n$extra\n',
          ),
          isNull,
        );
      });
    }

    test('VLC starts by Otter\'s way, and only VLC', () {
      String command(String exec) => parseDesktopEntry(
        'x',
        '[Desktop Entry]\nType=Application\nName=X\nExec=$exec\n',
      )!.command;
      expect(
        command('/usr/bin/vlc --started-from-file %U'),
        'vlc --started-from-file',
      );
      expect(command('/usr/bin/vlc-wrapper'), '/usr/bin/vlc-wrapper');
    });

    test('without an Icon, is pictured by its id or its program', () {
      String? icon(String id, Set<String> pictures) => parseDesktopEntry(
        id,
        '[Desktop Entry]\nType=Application\nName=X\nExec=/usr/bin/zenity %u\n',
        findIcon: (icon) => pictures.contains(icon) ? '/icons/$icon' : null,
      )!.icon;
      expect(icon('org.gnome.Zenity', {'zenity'}), '/icons/zenity');
      expect(
        icon('org.gnome.Zenity', {'zenity', 'org.gnome.Zenity'}),
        '/icons/org.gnome.Zenity',
      );
      expect(icon('org.gnome.Zenity', {}), isNull);
    });

    test('is left out when TryExec names a missing program', () {
      const text =
          '[Desktop Entry]\nType=Application\nName=X\nExec=x\nTryExec=x\n';
      expect(parseDesktopEntry('x', text, installed: (_) => false), isNull);
      expect(parseDesktopEntry('x', text, installed: (_) => true), isNotNull);
    });
  });

  group('in a Linux root', () {
    late Directory root;
    late String path;

    setUp(() {
      root = Directory.systemTemp.createTempSync('otter_entries');
      path = root.path.replaceAll(r'\', '/');
    });
    tearDown(() => root.deleteSync(recursive: true));

    void write(String guest, String text) => File('$path$guest')
      ..createSync(recursive: true)
      ..writeAsStringSync(text);

    String entry(String name, {String extra = ''}) =>
        '[Desktop Entry]\nType=Application\nName=$name\nExec=$name\n$extra';

    test('lists programs by name, with icons, and root\'s own win', () {
      write('/usr/share/applications/zeta.desktop', entry('Zeta'));
      write(
        '/usr/share/applications/alpha.desktop',
        entry('alpha', extra: 'Icon=alpha\n'),
      );
      write('/usr/share/applications/kde/tool.desktop', entry('Tool'));
      write(
        '/usr/share/applications/hidden.desktop',
        entry('Hidden', extra: 'NoDisplay=true\n'),
      );
      write('/usr/share/applications/notes.txt', 'not an entry');
      write('/usr/share/icons/hicolor/48x48/apps/alpha.png', 'small');
      write('/usr/share/icons/hicolor/256x256/apps/alpha.png', 'large');
      write('/usr/share/applications/editor.desktop', entry('Editor'));
      write(
        '/root/.local/share/applications/editor.desktop',
        entry('My editor'),
      );

      final entries = readDesktopEntries(path);
      expect(entries.where((e) => e.listed).map((e) => e.name), [
        'alpha',
        'My editor',
        'Tool',
        'Zeta',
      ]);
      expect(entries.where((e) => !e.listed).map((e) => e.name), ['Hidden']);
      expect(
        entries.first.icon,
        '$path/usr/share/icons/hicolor/256x256/apps/alpha.png',
      );
      expect(entries.firstWhere((e) => e.name == 'Tool').id, 'kde-tool');
    });

    test('finds icons by path, scalable and in pixmaps', () {
      write('/usr/share/icons/hicolor/scalable/apps/vector.svg', '<svg/>');
      write('/usr/share/pixmaps/old.png', 'png');
      write('/opt/app/logo.png', 'png');
      expect(
        findIcon(path, 'vector'),
        '$path/usr/share/icons/hicolor/scalable/apps/vector.svg',
      );
      expect(findIcon(path, 'old.png'), '$path/usr/share/pixmaps/old.png');
      expect(findIcon(path, '/opt/app/logo.png'), '$path/opt/app/logo.png');
      expect(findIcon(path, '/opt/app/logo.xpm'), isNull);
      expect(findIcon(path, 'missing'), isNull);
    });

    test('knows installed programs by path and by name', () {
      write('/usr/bin/foot', '');
      expect(isInstalled(path, 'foot'), isTrue);
      expect(isInstalled(path, '/usr/bin/foot'), isTrue);
      expect(isInstalled(path, 'missing'), isFalse);
    });

    test('follows links that point anywhere in Linux', () {
      write('/etc/alternatives/editor', '');
      Directory('$path/usr/bin').createSync(recursive: true);
      Link('$path/usr/bin/editor').createSync('/etc/alternatives/editor');
      Link('$path/usr/bin/ed').createSync('editor');
      expect(inRoot(path, '/usr/bin/ed'), '$path/etc/alternatives/editor');
      expect(isInstalled(path, 'editor'), isTrue);
      Link('$path/usr/bin/broken').createSync('/nowhere');
      expect(isInstalled(path, 'broken'), isFalse);
    }, skip: Platform.isWindows ? 'links need extra rights on Windows' : false);
  });
}
