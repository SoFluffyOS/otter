import 'dart:io';

/// What kind of file a name is, by Debian's own database: the
/// `shared-mime-info` package, which programs with windows bring along, as
/// its specification describes it.
class FileTypes {
  const FileTypes({
    this.endings = const {},
    this.parents = const {},
    this.aliases = const {},
  });

  /// Types by what a name ends with, in lowercase and without the first
  /// dot: `tar.gz`. Some endings mean more than one.
  final Map<String, List<String>> endings;

  /// What else a type is: an SVG picture is also XML.
  final Map<String, List<String>> parents;

  /// The type behind another name for it.
  final Map<String, String> aliases;

  /// The types of a file called [name], the most telling first. Empty when
  /// nobody knows.
  List<String> of(String name) {
    final lower = name.toLowerCase();
    var dot = lower.indexOf('.');
    List<String>? direct;
    // The longest ending says the most.
    while (dot >= 0 && direct == null) {
      direct = endings[lower.substring(dot + 1)];
      dot = lower.indexOf('.', dot + 1);
    }
    if (direct == null) return const [];
    final types = [...direct];
    for (var i = 0; i < types.length; i++) {
      for (final parent in [
        ...?parents[types[i]],
        if (types[i].startsWith('text/')) 'text/plain',
      ]) {
        if (!types.contains(parent)) types.add(parent);
      }
    }
    return types;
  }

  /// [type] by the name the database has for it.
  String named(String type) => aliases[type] ?? type;
}

/// The database in the Linux root folder at [root], or an empty one.
FileTypes readFileTypes(String root) {
  List<String> lines(String name) {
    try {
      return File('$root/usr/share/mime/$name').readAsLinesSync();
    } on FileSystemException {
      return const [];
    }
  }

  final endings = <String, List<String>>{};
  final weights = <String, int>{};
  for (final line in lines('globs2')) {
    // 50:application/pdf:*.pdf, and some with flags after it.
    final parts = line.split(':');
    if (line.startsWith('#') || parts.length < 3) continue;
    final glob = parts[2];
    if (!glob.startsWith('*.') || glob.contains(RegExp(r'[*?\[]'), 1)) {
      continue;
    }
    // Only for names in capitals, which say the same elsewhere.
    if (parts.length > 3 && parts[3].split(',').contains('cs')) continue;
    final ending = glob.substring(2).toLowerCase();
    final weight = int.tryParse(parts[0]) ?? 50;
    final best = weights[ending] ?? 0;
    if (weight < best) continue;
    if (weight > best) endings[ending] = [];
    weights[ending] = weight;
    final types = endings[ending]!;
    if (!types.contains(parts[1])) types.add(parts[1]);
  }
  final parents = <String, List<String>>{};
  for (final line in lines('subclasses')) {
    if (line.split(' ') case [final type, final parent]) {
      (parents[type] ??= []).add(parent);
    }
  }
  final aliases = <String, String>{};
  for (final line in lines('aliases')) {
    if (line.split(' ') case [final alias, final type]) aliases[alias] = type;
  }
  return FileTypes(endings: endings, parents: parents, aliases: aliases);
}
