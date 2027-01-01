/// [path] as a shell reads it back whole: as it is where that's safe, else
/// quoted. [cmd] is for the shell of Windows.
String quotePath(String path, {bool cmd = false}) {
  if (cmd) {
    // A name on Windows can't have a quote in it.
    return RegExp(r'^[\w@+=:.\\/-]+$').hasMatch(path) ? path : '"$path"';
  }
  if (RegExp(r'^[\w@%+=:,./-]+$').hasMatch(path)) return path;
  if (!path.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
    return "'${path.replaceAll("'", r"'\''")}'";
  }
  // A line break typed as it is would run what comes before it.
  final escaped = path.replaceAllMapped(
    RegExp(r"[\x00-\x1f\x7f\\']"),
    (match) => switch (match[0]!) {
      r'\' => r'\\',
      "'" => r"\'",
      final other =>
        '\\${other.codeUnitAt(0).toRadixString(8).padLeft(3, '0')}',
    },
  );
  return "\$'$escaped'";
}
