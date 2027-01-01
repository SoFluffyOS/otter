import 'dart:io';
import 'dart:ui' show Locale;

/// A program Debian lists for people to start: a `.desktop` file, as the
/// freedesktop.org Desktop Entry Specification describes it.
class DesktopEntry {
  const DesktopEntry({
    required this.id,
    required this.name,
    required this.command,
    this.names = const {},
    this.words = const {},
    this.icon,
    this.windowClass,
    this.listed = true,
    this.types = const [],
    this.exec,
  });

  /// The file's name without `.desktop`, such as `org.gnome.Calculator`.
  final String id;

  /// The program's name, untranslated.
  final String name;

  /// Translated names, by locale such as `vi` or `pt_BR`.
  final Map<String, String> names;

  /// What else people call the program or look for it by: its
  /// `GenericName`, such as "Image Editor", and its `Keywords`. By locale
  /// as in [names], with the untranslated ones under an empty one.
  final Map<String, List<String>> words;

  /// What starts the program, for `/bin/sh -c`, without the field codes
  /// that stand for files and links.
  final String command;

  /// The program's picture, as a path on the device, when one was found.
  final String? icon;

  /// `StartupWMClass`: the app id the program's windows give, when it
  /// isn't [id].
  final String? windowClass;

  /// Whether the launcher lists it. A program that asks not to be listed
  /// (`NoDisplay`), or only on other desktops (`OnlyShowIn`), such as a
  /// dialog tool, still names and pictures its windows.
  final bool listed;

  /// `MimeType`: the types of files it opens.
  final List<String> types;

  /// `Exec` as it is in the file, with the field codes [command] leaves
  /// out.
  final String? exec;

  /// What starts the program with [file], a path in Linux.
  String commandFor(String file) {
    final quoted = "'${file.replaceAll("'", r"'\''")}'";
    final exec = this.exec ?? command;
    final code = RegExp(r'"?%[fFuU]"?(?=\s|$)').firstMatch(exec);
    // One without a place for a file gets it at the end.
    if (code == null) return '$command $quoted';
    return '${_withoutCodes(exec.substring(0, code.start))} $quoted '
            '${_withoutCodes(exec.substring(code.end))}'
        .trim();
  }

  /// The name in [locale]'s language, or [name] without a translation.
  String nameIn(Locale locale) =>
      names['${locale.languageCode}_${locale.countryCode}'] ??
      names[locale.languageCode] ??
      name;

  /// What a search finds the program by besides [nameIn]: its untranslated
  /// name, the command it runs, the last part of [id] (`org.gimp.GIMP`),
  /// and its [words], untranslated and in [locale]'s language.
  List<String> keywordsIn(Locale locale) => [
    name,
    program,
    id.split('.').last,
    ...?words[''],
    ...?words[locale.languageCode],
    ...?words['${locale.languageCode}_${locale.countryCode}'],
  ];

  /// The name of the program [command] runs, without its folder.
  String get program => command.split(RegExp(r'\s+')).first.split('/').last;

  /// Whether a window whose Wayland app id is [appId] is this program's.
  bool owns(String appId) {
    if (appId.isEmpty) return false;
    final wanted = appId.toLowerCase();
    return wanted == id.toLowerCase() || wanted == windowClass?.toLowerCase();
  }
}

/// The [DesktopEntry] in [text], the file `<id>.desktop`, or null when it
/// isn't a program with windows: not an application, hidden (removed),
/// run in a terminal, or (by [installed]) missing. One that asks not to be
/// listed, or only on other desktops, comes back unlisted.
/// [findIcon] turns the `Icon` key into a picture's path; without one,
/// the picture named after [id] or the program `Exec` runs is used.
DesktopEntry? parseDesktopEntry(
  String id,
  String text, {
  String? Function(String icon)? findIcon,
  bool Function(String program)? installed,
}) {
  final values = <String, String>{};
  final names = <String, String>{};
  final words = <String, List<String>>{};
  var inEntry = false;
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    if (line.startsWith('[')) {
      inEntry = line == '[Desktop Entry]';
      continue;
    }
    if (!inEntry) continue;
    final equals = line.indexOf('=');
    if (equals <= 0) continue;
    final key = line.substring(0, equals).trim();
    final value = _unescape(line.substring(equals + 1).trim());
    final match = RegExp(r'^(\w+)(?:\[([^\]]+)\])?$').firstMatch(key);
    // A locale may carry an encoding or modifier: pt_BR.UTF-8@euro.
    final locale = match?.group(2)?.split(RegExp('[.@]')).first;
    if (match?.group(1) case 'GenericName' || 'Keywords') {
      (words[locale ?? ''] ??= []).addAll([
        for (final word in value.split(';'))
          if (word.trim().isNotEmpty) word.trim(),
      ]);
    } else if (match?.group(1) == 'Name' && locale != null) {
      names[locale] = value;
    } else if (!key.contains('[')) {
      values[key] = value;
    }
  }
  bool flag(String key) => values[key]?.toLowerCase() == 'true';
  final name = values['Name'], exec = values['Exec'];
  if (values['Type'] != 'Application' ||
      name == null ||
      name.isEmpty ||
      exec == null ||
      flag('Hidden') ||
      flag('Terminal')) {
    return null;
  }
  if (values['TryExec'] case final program? when installed != null) {
    if (!installed(program)) return null;
  }
  final command = _withoutCodes(exec);
  if (command.isEmpty) return null;
  final icon = values['Icon'];
  final program = command.split(RegExp(r'\s+')).first.split('/').last;
  // Kept in step with DesktopEntry.program.
  return DesktopEntry(
    id: id,
    name: name,
    names: names,
    words: words,
    command: command,
    icon: icon != null && icon.isNotEmpty
        ? findIcon?.call(icon)
        : findIcon?.call(id) ?? findIcon?.call(program),
    windowClass: values['StartupWMClass'],
    types: [
      for (final type in (values['MimeType'] ?? '').split(';'))
        if (type.trim().isNotEmpty) type.trim(),
    ],
    exec: exec,
    listed: !flag('NoDisplay') && !values.containsKey('OnlyShowIn'),
  );
}

/// [exec] without the field codes that stand for files and names.
String _withoutCodes(String exec) => exec
    .replaceAll(RegExp(r'(^|\s)"?%[fFuUdDnNickvm]"?(?=\s|$)'), '')
    .replaceAll('%%', '%')
    .trim()
    // VLC names its own, which doesn't start here: `LinuxVlc` has one.
    .replaceFirst(RegExp(r'^/usr/bin/vlc(?=\s|$)'), 'vlc');

String _unescape(String value) => value.replaceAllMapped(
  RegExp(r'\\(.)'),
  (m) => switch (m.group(1)) {
    's' => ' ',
    'n' => '\n',
    't' => '\t',
    'r' => '\r',
    final other => other!,
  },
);

/// The programs to list from the Linux root at [root] on the device:
/// Debian's `/usr/share/applications` and the ones installed for root,
/// which win when they share an id. Sorted by name.
List<DesktopEntry> readDesktopEntries(String root) {
  final found = <String, DesktopEntry>{};
  for (final folder in const [
    '/usr/share/applications',
    '/usr/local/share/applications',
    '/root/.local/share/applications',
  ]) {
    final base = '$root$folder';
    final List<FileSystemEntity> files;
    try {
      files = Directory(base).listSync(recursive: true, followLinks: false);
    } on FileSystemException {
      continue;
    }
    for (final file in files) {
      final path = file.path.replaceAll(r'\', '/');
      if (!path.endsWith('.desktop')) continue;
      // A file in a subfolder is `subfolder-name`, as the spec says.
      final id = path
          .substring(base.length + 1, path.length - '.desktop'.length)
          .replaceAll('/', '-');
      final host = inRoot(root, path.substring(root.length));
      if (host == null) continue;
      try {
        final text = File(host).readAsStringSync();
        final entry = parseDesktopEntry(
          id,
          text,
          findIcon: (icon) => findIcon(root, icon),
          installed: (program) => isInstalled(root, program),
        );
        if (entry == null) {
          found.remove(id);
        } else {
          found[id] = entry;
        }
      } on FileSystemException {
        continue;
      } on FormatException {
        continue;
      }
    }
  }
  return found.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

/// The device path for the Linux path [guest] in the root at [root],
/// following links that point anywhere in Linux, or null when nothing is
/// there.
String? inRoot(String root, String guest) {
  var path = guest;
  for (var hops = 0; hops < 16; hops++) {
    final host = '$root$path';
    switch (FileSystemEntity.typeSync(host, followLinks: false)) {
      case FileSystemEntityType.notFound:
        return null;
      case FileSystemEntityType.link:
        final target = Link(host).targetSync();
        path = target.startsWith('/')
            ? target
            : '${path.substring(0, path.lastIndexOf('/'))}/$target';
      default:
        return host;
    }
  }
  return null;
}

/// Whether [program], a path or a name looked up in Debian's `PATH`, is
/// in the root at [root].
bool isInstalled(String root, String program) {
  if (program.startsWith('/')) return inRoot(root, program) != null;
  return const [
    '/usr/local/bin',
    '/usr/bin',
    '/bin',
    '/usr/local/sbin',
    '/usr/sbin',
    '/sbin',
    '/root/.local/bin',
  ].any((folder) => inRoot(root, '$folder/$program') != null);
}

/// The picture for the `Icon` value [icon], as a device path: a path, or a
/// name looked up in the hicolor theme (largest first, then scalable) and
/// in `/usr/share/pixmaps`. PNG and SVG only.
String? findIcon(String root, String icon) {
  if (icon.startsWith('/')) {
    final lower = icon.toLowerCase();
    if (!lower.endsWith('.png') && !lower.endsWith('.svg')) return null;
    return inRoot(root, icon);
  }
  final name = icon.replaceAll(RegExp(r'\.(png|svg|xpm)$'), '');
  for (final folder in [
    for (final theme in const ['hicolor', 'Adwaita'])
      for (final size in const [
        '256x256',
        '128x128',
        '512x512',
        '96x96',
        '64x64',
        '48x48',
      ])
        '/usr/share/icons/$theme/$size/apps',
    '/usr/share/icons/hicolor/scalable/apps',
    '/usr/share/icons/Adwaita/scalable/apps',
    '/usr/share/pixmaps',
  ]) {
    for (final type in const ['png', 'svg']) {
      if (inRoot(root, '$folder/$name.$type') case final host?) return host;
    }
  }
  return null;
}
