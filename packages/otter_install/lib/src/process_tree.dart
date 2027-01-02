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
  final (:children, :started, names: _) = _processes(proc);
  final found = <(int, int)>[];
  final queue = [...?children[root]];
  while (queue.isNotEmpty) {
    final pid = queue.removeAt(0);
    found.add((pid, started[pid]!));
    queue.addAll(children[pid] ?? const []);
  }
  return found;
}

/// Whether the shell started as [root] runs any program now, in front or in
/// the background. Under PRoot, [root] is PRoot and the shell its one child.
bool runsPrograms(int root, {String proc = '/proc'}) {
  final (:children, :names, started: _) = _processes(proc);
  var shell = root;
  while (names[shell] == 'libproot.so') {
    final under = children[shell] ?? const [];
    if (under.length != 1) return under.isNotEmpty;
    shell = under.single;
  }
  return children[shell]?.isNotEmpty ?? false;
}

/// Every process there is a look at, by its parent and its id.
({Map<int, List<int>> children, Map<int, int> started, Map<int, String> names})
_processes(String proc) {
  final children = <int, List<int>>{};
  final started = <int, int>{};
  final names = <int, String>{};
  final List<FileSystemEntity> entries;
  try {
    entries = Directory(proc).listSync();
  } on FileSystemException {
    return (children: children, started: started, names: names);
  }
  for (final entry in entries) {
    final pid = int.tryParse(entry.uri.pathSegments.lastWhere((s) => s != ''));
    if (pid == null) continue;
    final stat = _stat(pid, proc);
    if (stat == null) continue;
    children.putIfAbsent(stat.parent, () => []).add(pid);
    started[pid] = stat.started;
    names[pid] = stat.name;
  }
  return (children: children, started: started, names: names);
}

/// When [pid] started, in clock ticks since boot, or null when it's gone.
int? startTime(int pid, {String proc = '/proc'}) => _stat(pid, proc)?.started;

/// A process's name, parent and start time from `/proc/<pid>/stat`. The name
/// in parentheses may hold spaces, so fields count from its end.
({String name, int parent, int started})? _stat(int pid, String proc) {
  final String text;
  try {
    text = File('$proc/$pid/stat').readAsStringSync();
  } on FileSystemException {
    return null;
  }
  final end = text.lastIndexOf(')');
  final fields = text.substring(end + 2).split(' ');
  // After the name: state, ppid, … and the start time, field 22 overall.
  if (fields.length < 20) return null;
  final parent = int.tryParse(fields[1]);
  final started = int.tryParse(fields[19]);
  if (parent == null || started == null) return null;
  return (
    name: text.substring(text.indexOf('(') + 1, end),
    parent: parent,
    started: started,
  );
}
