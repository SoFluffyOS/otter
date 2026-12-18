import 'dart:io';

/// The bytes free for this app on the disk that holds [path], from `df`,
/// or null where that can't be told, such as on Windows.
Future<int?> freeBytes(String path) async {
  final df = File('/system/bin/df').existsSync() ? '/system/bin/df' : 'df';
  try {
    var folder = Directory(path);
    while (!folder.existsSync() && folder.parent.path != folder.path) {
      folder = folder.parent;
    }
    final result = await Process.run(df, ['-Pk', folder.path]);
    if (result.exitCode != 0) return null;
    return parseDfAvailable('${result.stdout}');
  } on ProcessException {
    return null;
  }
}

/// The "Available" column of `df -Pk` output, in bytes.
int? parseDfAvailable(String output) {
  final lines = output.trim().split('\n');
  if (lines.length < 2) return null;
  // A long device name can push the numbers onto a line of their own; the
  // columns count from the end.
  final fields = lines.last.trim().split(RegExp(r'\s+'));
  if (fields.length < 4) return null;
  final kib = int.tryParse(fields[fields.length - 3]);
  return kib == null ? null : kib * 1024;
}
