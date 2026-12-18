/// One paragraph of a Debian control file, such as a package in `Packages`
/// or the header of `InRelease`. Field names keep their case.
typedef ControlParagraph = Map<String, String>;

/// The paragraphs of a control file. A line that starts with a space or tab
/// continues the field above it, and the lines are joined with newlines.
List<ControlParagraph> parseControl(String text) {
  final paragraphs = <ControlParagraph>[];
  var current = <String, String>{};
  String? field;
  for (final raw in text.split('\n')) {
    final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
    if (line.trim().isEmpty) {
      if (current.isNotEmpty) paragraphs.add(current);
      current = {};
      field = null;
      continue;
    }
    if (line.startsWith(' ') || line.startsWith('\t')) {
      if (field != null) current[field] = '${current[field]}\n${line.trim()}';
      continue;
    }
    final colon = line.indexOf(':');
    if (colon <= 0) continue;
    field = line.substring(0, colon);
    current[field] = line.substring(colon + 1).trim();
  }
  if (current.isNotEmpty) paragraphs.add(current);
  return paragraphs;
}

/// The signed text of a clearsigned `InRelease`, without the armor and with
/// dash-escaped lines restored. `verifyClearsigned` checks the signature.
String clearsignedText(String text) {
  const begin = '-----BEGIN PGP SIGNED MESSAGE-----';
  const end = '-----BEGIN PGP SIGNATURE-----';
  final start = text.indexOf(begin);
  if (start < 0) return text;
  final lineEnd = text.indexOf('\n', start);
  if (lineEnd < 0) return '';
  final lines = text.substring(lineEnd + 1).split('\n');
  final body = <String>[];
  var inHeader = true;
  for (final raw in lines) {
    final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
    if (inHeader) {
      // Armor headers such as "Hash: SHA512" end at the first empty line.
      if (line.isEmpty) inHeader = false;
      continue;
    }
    if (line.startsWith(end)) break;
    body.add(line.startsWith('- ') ? line.substring(2) : line);
  }
  return body.join('\n');
}

/// The SHA-256 of each file a `Release` names, by path, with its size.
Map<String, ({String sha256, int size})> releaseHashes(String release) {
  final header = parseControl(release).firstOrNull ?? const {};
  final hashes = <String, ({String sha256, int size})>{};
  for (final line in (header['SHA256'] ?? '').split('\n')) {
    final parts = line.trim().split(RegExp(r'\s+'));
    if (parts.length != 3) continue;
    final size = int.tryParse(parts[1]);
    if (size == null) continue;
    hashes[parts[2]] = (sha256: parts[0].toLowerCase(), size: size);
  }
  return hashes;
}
