import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_runtime/services/debian/control.dart';
import 'package:otter_runtime/services/debian/deb_unpacker.dart';
import 'package:otter_runtime/services/debian/debian_keys.dart';
import 'package:otter_runtime/services/debian/install_types.dart';
import 'package:otter_runtime/services/debian/openpgp.dart';
import 'package:otter_runtime/services/debian/package_index.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/process_run.dart';
import 'package:otter_runtime/services/proot_binary.dart';
import 'package:otter_runtime/services/proot_runtime.dart';

/// Gets files from a Debian mirror.
abstract interface class DebianMirror {
  /// Where the files come from, as a person reads it.
  String get label;

  /// The bytes at [path] under the mirror's root, such as
  /// `dists/trixie/InRelease`. [received] hears of each chunk.
  Future<Uint8List> fetch(String path, {void Function(int bytes)? received});

  void close();
}

/// Debian's own mirror network, over HTTPS.
class HttpDebianMirror implements DebianMirror {
  HttpDebianMirror({Uri? base})
    : base = base ?? Uri.parse('https://deb.debian.org/debian/');

  final Uri base;
  late final _source = HttpSource(base);

  @override
  String get label => base.host;

  @override
  Future<Uint8List> fetch(String path, {void Function(int bytes)? received}) =>
      _source.fetch(path, received: received);

  @override
  void close() => _source.close();
}

/// Debian's name for the processor [abi] names: an Android ABI such as
/// `arm64-v8a`, or a machine such as `aarch64` from `uname -m`.
String? debianArchitecture(String abi) => switch (abi) {
  'arm64-v8a' || 'aarch64' || 'arm64' => 'arm64',
  'armeabi-v7a' || 'armv7l' || 'armv8l' || 'armhf' => 'armhf',
  'x86_64' || 'amd64' => 'amd64',
  _ => null,
};

/// What Debian looks up names with when the device's own resolver can't
/// be reached from inside, as on Android: Google Public DNS.
const publicNameservers = ['8.8.8.8', '8.8.4.4'];

/// Installs Debian the way `debootstrap --variant=minbase` does, from
/// Debian's own packages, then sets it up under PRoot.
class DebianInstaller implements LinuxInstaller {
  DebianInstaller({
    required this.folders,
    required this.architecture,
    required this.proot,
    DebianMirror? mirror,
    this.suite = 'trixie',
    ProcessStarter? start,
    String? chmod,
    List<String>? nameservers,
    List<OpenPgpRsaKey>? trustedKeys,
    Future<int?> Function(String path)? freeSpace,
  }) : mirror = mirror ?? HttpDebianMirror(),
       freeSpace = freeSpace ?? freeBytes,
       trustedKeys = trustedKeys ?? debianArchiveKeys,
       nameservers = nameservers ?? publicNameservers,
       _start = start ?? startProcess,
       chmod = chmod ?? hostChmod();

  final LinuxFolders folders;

  /// Debian's name for this device's processor, such as `arm64`.
  final String architecture;
  final ProotBinary proot;
  final DebianMirror mirror;

  /// The keys `InRelease` must be signed with: Debian's archive key.
  final List<OpenPgpRsaKey> trustedKeys;

  /// The bytes free on the disk that holds a path, or null if unknown.
  final Future<int?> Function(String path) freeSpace;

  /// Room kept beyond the packages, for dpkg's database and logs.
  static const spareBytes = 64 * 1024 * 1024;

  /// Debian's release, by codename.
  final String suite;
  final String chmod;

  /// What Debian asks to look up names. The host's own resolver isn't
  /// reachable from inside on Android.
  @override
  final List<String> nameservers;
  final ProcessStarter _start;

  @override
  String get source => mirror.label;

  @override
  Future<DebianInfo?> installed() async {
    final marker = File(folders.marker);
    if (!await marker.exists() || !await Directory(folders.root).exists()) {
      return null;
    }
    try {
      return DebianInfo.fromJson(jsonDecode(await marker.readAsString()));
    } on FormatException {
      return null;
    }
  }

  @override
  Future<DebianPlan> plan({InstallCancel? cancel}) =>
      _reaching(() => _plan(cancel));

  /// Network failures, as the person should read them.
  static Future<T> _reaching<T>(Future<T> Function() work) async {
    try {
      return await reachNetwork(work);
    } on NetworkFailed catch (failure) {
      throw InstallFailed.network(failure);
    }
  }

  Future<DebianPlan> _plan(InstallCancel? cancel) async {
    final signed = await mirror.fetch('dists/$suite/InRelease');
    final release = utf8.decode(signed);
    cancel?.check();
    // Every other file is checked against a hash in it, so it has to be
    // Debian's own: TLS only says which server sent it.
    if (!verifyClearsigned(release, trustedKeys)) {
      throw const InstallFailed(InstallProblem.signature);
    }
    final hashes = releaseHashes(clearsignedText(release));
    // The gzip copy unpacks in native code; xz only in Dart.
    final base = 'main/binary-$architecture/Packages';
    final name = hashes.containsKey('$base.gz') ? '$base.gz' : '$base.xz';
    final expected = hashes[name];
    if (expected == null) {
      throw InstallFailed(InstallProblem.noPackages, subject: architecture);
    }
    final index = await mirror.fetch('dists/$suite/$name');
    cancel?.check();
    _verify(index, expected.sha256, expected.size, name);
    final packages = await Isolate.run(() => _choose(index, name));
    return DebianPlan(
      suite: suite,
      architecture: architecture,
      packages: packages,
      lists: {'$suite/InRelease': signed, '$suite/$name': index},
    );
  }

  static List<DebianPackage> _choose(Uint8List index, String name) {
    final bytes = name.endsWith('.gz')
        ? GZipDecoder().decodeBytes(index, verify: true)
        : XZDecoder().decodeBytes(index, verify: true);
    final packages = PackageIndex.parse(latin1.decode(bytes));
    return packages.resolve(packages.minimalBase);
  }

  static void _verify(Uint8List bytes, String sha, int size, String what) {
    if (bytes.length != size || sha256.convert(bytes).toString() != sha) {
      throw InstallFailed(InstallProblem.checksum, subject: what);
    }
  }

  /// Fetches, unpacks and sets up [plan], then puts it in place. On any
  /// failure, or a cancel, what was put together is deleted.
  @override
  Future<DebianInfo> install(
    DebianPlan plan, {
    void Function(InstallProgress progress)? onProgress,
    InstallCancel? cancel,
  }) async {
    final token = cancel ?? InstallCancel();
    void report(
      InstallStep step,
      double? fraction,
      InstallActivity activity, [
      String subject = '',
    ]) => onProgress?.call((
      step: step,
      fraction: fraction,
      activity: activity,
      subject: subject,
    ));
    final stage = folders.staging;
    try {
      await _clear(stage);
      // The downloads and what they unpack to are on disk together.
      final needed = plan.downloadBytes + plan.installedBytes + spareBytes;
      final free = await freeSpace(folders.linux);
      if (free != null && free < needed) {
        throw InstallFailed(InstallProblem.space, subject: '$needed/$free');
      }
      await Directory('$stage/var/cache/apt/archives').create(recursive: true);
      await _reaching(() => _download(plan, stage, token, report));
      await _unpack(plan, stage, token, report);
      await _configure(plan, stage, token, report);
      report(InstallStep.finish, null, InstallActivity.finishing);
      if (await _fillLists(plan, stage, token)) {
        await _upgrade(stage, token, report);
      }
      final info = DebianInfo(
        suite: plan.suite,
        architecture: plan.architecture,
        installedAt: DateTime.now(),
        packages: plan.packages.length,
        installedBytes: plan.installedBytes,
      );
      await _clear(folders.root);
      await Directory(stage).rename(folders.root);
      await File(folders.marker).writeAsString(jsonEncode(info.toJson()));
      return info;
    } catch (_) {
      await _clear(stage);
      rethrow;
    }
  }

  Future<void> _download(
    DebianPlan plan,
    String stage,
    InstallCancel cancel,
    _Report report,
  ) async {
    final total = plan.downloadBytes;
    var received = 0;
    final queue = List.of(plan.packages);
    report(
      InstallStep.download,
      0,
      InstallActivity.downloadingFrom,
      mirror.label,
    );
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        cancel.check();
        final package = queue.removeAt(0);
        final bytes = await mirror.fetch(
          package.filename,
          received: (n) {
            received += n;
            report(
              InstallStep.download,
              total == 0 ? null : (received / total).clamp(0, 1),
              InstallActivity.downloading,
              package.name,
            );
          },
        );
        cancel.check();
        _verify(bytes, package.sha256, package.size, package.name);
        await File(_debPath(stage, package)).writeAsBytes(bytes);
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
  }

  static String _debPath(String stage, DebianPackage package) =>
      '$stage/var/cache/apt/archives/${package.filename.split('/').last}';

  Future<void> _unpack(
    DebianPlan plan,
    String stage,
    InstallCancel cancel,
    _Report report,
  ) async {
    final chmod = this.chmod;
    final architecture = plan.architecture;
    final dpkg = plan.packages.where((p) => p.name == 'dpkg').firstOrNull;
    await _skeleton(stage, chmod, architecture, dpkg?.version);
    for (final (i, package) in plan.packages.indexed) {
      cancel.check();
      report(
        InstallStep.unpack,
        i / plan.packages.length,
        InstallActivity.unpacking,
        package.name,
      );
      final deb = _debPath(stage, package);
      try {
        await _unpackOne(stage, deb, chmod);
      } on Object catch (error) {
        throw InstallFailed(
          InstallProblem.unpack,
          subject: package.name,
          details: '$error',
        );
      }
    }
  }

  Future<void> _configure(
    DebianPlan plan,
    String stage,
    InstallCancel cancel,
    _Report report,
  ) async {
    cancel.check();
    report(InstallStep.configure, 0, InstallActivity.settingUp, 'Debian');
    await Directory(folders.tmp).create(recursive: true);
    final log = File(folders.log).openWrite();
    final tail = <String>[];
    final run = ProcessRun(
      _start(
        proot.executable,
        prootArguments(
          root: stage,
          folder: '/',
          command: ['/bin/sh', '-c', secondStage],
          linkToSymlink: proot.linkToSymlink,
          binds: prootBinds(proot, folders.fakeProc),
        ),
        environment: proot.environment(folders.tmp),
      ),
      windows: false,
    );
    void stop() => run.stop();
    cancel.addHook(stop);
    // dpkg says each package twice: once unpacking, once setting it up.
    final steps = plan.packages.length * 2;
    var done = 0;
    try {
      await for (final RuntimeLine(:text) in run.output) {
        log.writeln(text);
        tail.add(text);
        if (tail.length > 12) tail.removeAt(0);
        final unpacking = text.startsWith('Unpacking ');
        final setting = text.startsWith('Setting up ');
        if (unpacking || setting) {
          done++;
          final name = text.split(' ')[setting ? 2 : 1];
          report(
            InstallStep.configure,
            (done / steps).clamp(0, 1),
            setting ? InstallActivity.settingUp : InstallActivity.unpacking,
            name,
          );
        }
      }
      final code = await run.exitCode;
      cancel.check();
      if (code != 0) {
        throw InstallFailed(
          InstallProblem.setup,
          subject: '$code',
          details: tail.join('\n'),
        );
      }
    } finally {
      cancel.removeHook(stop);
      await log.close();
    }
    await _finishFiles(stage, plan.suite, nameservers);
  }

  /// Gives apt the lists of packages, so that `apt install` works at once, as
  /// in a Debian from its own installer. Without a network for the last part,
  /// apt still knows every package, and `apt update` gets the rest.
  /// Whether apt has all of them.
  Future<bool> _fillLists(
    DebianPlan plan,
    String stage,
    InstallCancel cancel,
  ) async {
    final lists = Directory('$stage/var/lib/apt/lists');
    await lists.create(recursive: true);
    for (final MapEntry(key: path, value: bytes) in plan.lists.entries) {
      // apt names each after its address, and reads them compressed too.
      final name = '$_source/dists/$path'.replaceAll('/', '_');
      await File('${lists.path}/$name').writeAsBytes(bytes);
    }
    cancel.check();
    // The lists of security fixes and updates, which are small. The
    // descriptions in full aren't: those wait for an `apt update`.
    final code = await _apt(stage, cancel, [
      for (final option in [
        'Acquire::Languages=none',
        'Acquire::Retries=0',
        'Acquire::http::Timeout=10',
      ]) ...['-o', option],
      'update',
    ], patience: updatePatience);
    return code == 0;
  }

  /// Brings in what Debian fixed since its last release, as its own installer
  /// does. Without a network for it, Debian is as released, and `apt upgrade`
  /// gets the fixes later.
  Future<void> _upgrade(
    String stage,
    InstallCancel cancel,
    _Report report,
  ) async {
    // All of it is there before the first package changes, so a network that
    // goes away leaves none half done.
    final downloaded = await _apt(stage, cancel, [
      '--download-only',
      'upgrade',
    ], patience: upgradePatience);
    if (downloaded == 0) {
      final tail = <String>[];
      final code = await _apt(
        stage,
        cancel,
        ['--no-download', 'upgrade'],
        onLine: (text) {
          tail.add(text);
          if (tail.length > 12) tail.removeAt(0);
          if (!text.startsWith('Setting up ')) return;
          report(
            InstallStep.finish,
            null,
            InstallActivity.settingUp,
            text.split(' ')[2],
          );
        },
      );
      if (code != 0) {
        throw InstallFailed(
          InstallProblem.setup,
          subject: '$code',
          details: tail.join('\n'),
        );
      }
    }
    await _apt(stage, cancel, ['clean']);
  }

  /// Runs apt-get inside [stage], and gives its exit code. Stops it after
  /// [patience].
  Future<int> _apt(
    String stage,
    InstallCancel cancel,
    List<String> arguments, {
    Duration? patience,
    void Function(String text)? onLine,
  }) async {
    cancel.check();
    final run = ProcessRun(
      _start(
        proot.executable,
        prootArguments(
          root: stage,
          folder: '/',
          command: [
            '/usr/bin/env',
            'DEBIAN_FRONTEND=noninteractive',
            'LC_ALL=C',
            '/usr/bin/apt-get',
            '-y',
            ...arguments,
          ],
          linkToSymlink: proot.linkToSymlink,
          binds: prootBinds(proot, folders.fakeProc),
        ),
        environment: proot.environment(folders.tmp),
      ),
      windows: false,
    );
    void stop() => run.stop();
    cancel.addHook(stop);
    final timer = patience == null ? null : Timer(patience, stop);
    try {
      await for (final RuntimeLine(:text) in run.output) {
        onLine?.call(text);
      }
      final code = await run.exitCode;
      cancel.check();
      return code;
    } finally {
      timer?.cancel();
      cancel.removeHook(stop);
    }
  }

  /// How long the last lists may take on a slow network.
  static const updatePatience = Duration(seconds: 45);

  /// How long the fixes may take to download.
  static const upgradePatience = Duration(minutes: 3);

  /// Where apt gets Debian from, without the `http://` before it.
  static const _source = 'deb.debian.org/debian';

  // Each step that runs on another isolate gets only plain values, never a
  // closure over this installer or a running process.
  static Future<void> _skeleton(
    String stage,
    String chmod,
    String architecture,
    String? dpkgVersion,
  ) => Isolate.run(() {
    // What debootstrap sets up before unpacking anything.
    final writer = RootfsWriter(stage, chmod: chmod);
    for (final folder in mergedUsr(architecture)) {
      writer.link(folder, 'usr/$folder');
      Directory('$stage/usr/$folder').createSync(recursive: true);
    }
    for (final folder in ['info', 'updates', 'triggers']) {
      Directory('$stage/var/lib/dpkg/$folder').createSync(recursive: true);
    }
    writer
      ..write(
        'var/lib/dpkg/status',
        dpkgVersion == null
            ? ''
            : 'Package: dpkg\nVersion: $dpkgVersion\n'
                  'Maintainer: unknown\nStatus: install ok installed\n\n',
      )
      ..write('var/lib/dpkg/available', '\n')
      ..write('var/lib/dpkg/info/dpkg.list', '');
  });

  static Future<void> _unpackOne(String stage, String deb, String chmod) =>
      Isolate.run(() {
        RootfsWriter(stage, chmod: chmod)
          ..unpackDeb(deb)
          ..finish();
      });

  static Future<void> _finishFiles(
    String stage,
    String suite,
    List<String> nameservers,
  ) => Isolate.run(() {
    const keyring = '/usr/share/keyrings/debian-archive-keyring.gpg';
    final writer = RootfsWriter(stage)
      ..write(
        'etc/apt/sources.list.d/debian.sources',
        'Types: deb\n'
            'URIs: http://$_source\n'
            'Suites: $suite $suite-updates\n'
            'Components: main\n'
            'Signed-By: $keyring\n'
            '\n'
            'Types: deb\n'
            'URIs: http://deb.debian.org/debian-security\n'
            'Suites: $suite-security\n'
            'Components: main\n'
            'Signed-By: $keyring\n',
      )
      // apt drops to its own user to download, which PRoot can't do.
      ..write(
        'etc/apt/apt.conf.d/01otter-proot',
        'APT::Sandbox::User "root";\n',
      )
      ..write('etc/hostname', 'otter\n')
      ..write(
        'etc/hosts',
        '127.0.0.1 localhost otter\n::1 localhost ip6-localhost ip6-loopback\n',
      )
      ..write(
        'etc/resolv.conf',
        [for (final server in nameservers) 'nameserver $server\n'].join(),
      );
    final legacy = File('$stage/etc/apt/sources.list');
    if (legacy.existsSync() && legacy.lengthSync() == 0) legacy.deleteSync();
    // The packages are installed; their files would only take up room.
    for (final entry in Directory(
      '$stage/var/cache/apt/archives',
    ).listSync(followLinks: false)) {
      if (entry is File && entry.path.endsWith('.deb')) entry.deleteSync();
    }
    writer.paths.forget();
  });

  /// Deletes the installed Debian and what was kept about it.
  @override
  Future<void> remove() async {
    final marker = File(folders.marker);
    if (await marker.exists()) await marker.delete();
    await _clear(folders.root);
    await _clear(folders.staging);
    await _clear(folders.tmp);
    await _clear(folders.fakeProc);
    if (await File(folders.log).exists()) await File(folders.log).delete();
  }

  Future<void> _clear(String path) => removeTree(path, chmod: chmod);

  @override
  void close() => mirror.close();
}

/// The folders debootstrap links into `/usr` on [architecture].
List<String> mergedUsr(String architecture) => [
  'bin',
  'sbin',
  'lib',
  ...switch (architecture) {
    'amd64' => const ['lib32', 'lib64', 'libx32'],
    _ => const <String>[],
  },
];

/// What runs inside the new root, as debootstrap's second stage does: the
/// core packages first, then everything unpacked and set up.
const secondStage = r'''
set -e
export DEBIAN_FRONTEND=noninteractive DEBCONF_NONINTERACTIVE_SEEN=true LC_ALL=C
cd /var/cache/apt/archives
deb() { for p in "$@"; do for f in "$p"_*.deb; do [ -e "$f" ] && echo "$f"; done; done; return 0; }
core() { f=$(deb "$@"); [ -z "$f" ] || dpkg --force-depends --install $f; }
core base-passwd
core base-files
core dpkg
[ -e /etc/localtime ] || ln -sf /usr/share/zoneinfo/Etc/UTC /etc/localtime
core libc6
core perl-base
rm -f /usr/bin/awk
core mawk
core debconf
ssd=/usr/sbin/start-stop-daemon
[ -e $ssd ] && mv $ssd $ssd.REAL
printf '#!/bin/sh\necho "Warning: Fake start-stop-daemon called, doing nothing"\n' > $ssd
chmod 755 $ssd
n=0
until dpkg --force-depends --skip-same-version --unpack *.deb; do
  n=$((n + 1))
  [ $n -lt 5 ] || exit 1
done
dpkg --configure --pending --force-configure-any --force-depends
if [ -e $ssd.REAL ]; then mv -f $ssd.REAL $ssd; else rm -f $ssd; fi
echo 'Debian is set up.'
''';

/// Tells how far an install has come.
typedef _Report = void Function(
  InstallStep step,
  double? fraction,
  InstallActivity activity, [
  String subject,
]);
