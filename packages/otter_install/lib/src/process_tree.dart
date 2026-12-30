import 'dart:io';

/// Asks every program under [root] to end, however deep, children before
/// their parents, and returns them for [forceTree]. PRoot ignores the
/// signal itself and ends once the programs it runs have. Linux and Android
/// only: elsewhere there is no `/proc` and the list is empty.
List<(int, int)> stopTree(
  int root, [
  ProcessSignal signal = ProcessSignal.sigterm,
]) {
  final tree = descendants(root);
  for (final (pid, _) in tree) {
    Process.killPid(pid, signal);
  }
  return tree;
}

/// Kills what is left of [tree], unless a process's id went to another
/// program meanwhile.
void forceTree(List<(int, int)> tree) {
  for (final (pid, started) in tree) {
    if (startTime(pid) == started) {
      Process.killPid(pid, ProcessSignal.sigkill);
    }
  }
}

/// The processes under [root], children before theirs, each with its
/// start time, read from [proc] (Linux and Android).
List<(int, int)> descendants(int root, {String proc = '/proc'}) {
  final children = <int, List<int>>{};
  final started = <int, int>{};
  final List<FileSystemEntity> entries;
  try {
    entries = Directory(proc).listSync();
  } on FileSystemException {
    return const [];
  }
  for (final entry in entries) {
    final pid = int.tryParse(entry.uri.pathSegments.lastWhere((s) => s != ''));
    if (pid == null) continue;
    final stat = _stat(pid, proc);
    if (stat == null) continue;
    children.putIfAbsent(stat.parent, () => []).add(pid);
    started[pid] = stat.started;
  }
  final found = <(int, int)>[];
  final queue = [...?children[root]];
  while (queue.isNotEmpty) {
    final pid = queue.removeAt(0);
    found.add((pid, started[pid]!));
    queue.addAll(children[pid] ?? const []);
  }
  return found;
}

/// When [pid] started, in clock ticks since boot, or null when it's gone.
int? startTime(int pid, {String proc = '/proc'}) => _stat(pid, proc)?.started;

/// A process's parent and start time from `/proc/<pid>/stat`. The name
/// in parentheses may hold spaces, so fields count from its end.
({int parent, int started})? _stat(int pid, String proc) {
  final String text;
  try {
    text = File('$proc/$pid/stat').readAsStringSync();
  } on FileSystemException {
    return null;
  }
  final fields = text.substring(text.lastIndexOf(')') + 2).split(' ');
  // After the name: state, ppid, … and the start time, field 22 overall.
  if (fields.length < 20) return null;
  final parent = int.tryParse(fields[1]);
  final started = int.tryParse(fields[19]);
  if (parent == null || started == null) return null;
  return (parent: parent, started: started);
}
