import 'dart:io';

/// Stand-ins for the `/proc` and `/sys` files Android keeps from apps, by
/// guest path. Programs such as `uptime`, `top` and `ps` read them and stop
/// when they can't. The numbers are plausible and fixed: nothing here says
/// anything true about the device beyond its processor count.
Map<String, String> fakeProcFiles({required int processors}) {
  final cpus = processors.clamp(1, 256);
  final perCpu = [
    for (var i = 0; i < cpus; i++) 'cpu$i 1200 0 900 50000 40 0 10 0 0 0',
  ];
  return {
    '/proc/loadavg': '0.10 0.08 0.04 1/120 1000\n',
    '/proc/uptime': '3600.00 ${(3600 * cpus * .9).toStringAsFixed(2)}\n',
    '/proc/version':
        'Linux version 6.1.0-otter (otter@android) (clang) #1 SMP PREEMPT\n',
    '/proc/stat': [
      'cpu  ${1200 * cpus} 0 ${900 * cpus} ${50000 * cpus} ${40 * cpus} 0 '
          '${10 * cpus} 0 0 0',
      ...perCpu,
      'intr 0',
      'ctxt 100000',
      'btime 1766016000',
      'processes 1000',
      'procs_running 1',
      'procs_blocked 0',
      'softirq 0 0 0 0 0 0 0 0 0 0 0',
      '',
    ].join('\n'),
    '/proc/vmstat': [
      'nr_free_pages 100000',
      'nr_inactive_anon 10000',
      'nr_active_anon 10000',
      'nr_inactive_file 10000',
      'nr_active_file 10000',
      'nr_dirty 0',
      'nr_writeback 0',
      'pgpgin 0',
      'pgpgout 0',
      'pswpin 0',
      'pswpout 0',
      'pgfault 0',
      'pgmajfault 0',
      '',
    ].join('\n'),
    '/proc/filesystems': [
      for (final fs in [
        'sysfs',
        'tmpfs',
        'proc',
        'devtmpfs',
        'devpts',
        'cgroup',
        'cgroup2',
        'pipefs',
        'sockfs',
        'fuse',
        'overlay',
      ])
        'nodev\t$fs',
      '\text4',
      '\tf2fs',
      '\tvfat',
      '',
    ].join('\n'),
    '/proc/sys/kernel/cap_last_cap': '40\n',
    '/proc/sys/kernel/pid_max': '32768\n',
    '/proc/sys/fs/inotify/max_user_watches': '8192\n',
  };
}

/// Writes [fakeProcFiles] under [folder] and returns PRoot's bindings for
/// them, host path to guest path. Rewritten each time, so a change to the
/// files reaches an existing install.
List<(String, String)> writeFakeProc(String folder) {
  final online = File('/sys/devices/system/cpu/online');
  final processors = online.existsSync()
      ? _countCpus(online.readAsStringSync())
      : Platform.numberOfProcessors;
  return [
    for (final MapEntry(key: guest, value: text) in fakeProcFiles(
      processors: processors,
    ).entries)
      (_write('$folder${guest.replaceAll('/', '_')}', text), guest),
  ];
}

String _write(String path, String text) {
  final file = File(path);
  if (!file.existsSync() || file.readAsStringSync() != text) {
    file
      ..createSync(recursive: true)
      ..writeAsStringSync(text);
  }
  return path;
}

/// The processors a kernel list such as `0-3,6` names.
int _countCpus(String list) {
  var count = 0;
  for (final part in list.trim().split(',')) {
    final ends = part.split('-').map(int.tryParse).toList();
    if (ends.any((e) => e == null)) continue;
    count += ends.length == 2 ? ends[1]! - ends[0]! + 1 : 1;
  }
  return count == 0 ? Platform.numberOfProcessors : count;
}
