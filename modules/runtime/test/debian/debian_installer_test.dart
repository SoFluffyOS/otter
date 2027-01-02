import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/services/debian/debian_installer.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_runtime/services/debian/debian_keys.dart';

import 'deb_unpacker_test.dart' show ar, tar;
import 'test_signer.dart';

/// A mirror that serves files from memory and records what was asked.
class FakeMirror implements DebianMirror {
  FakeMirror(this.files);

  final Map<String, List<int>> files;
  final fetched = <String>[];

  /// When set, a fetch of this path waits until completed.
  Completer<void>? hold;
  String? holdPath;

  /// When set, every fetch throws it.
  Object? failure;

  @override
  String get label => 'mirror.test';

  @override
  Future<Uint8List> fetch(
    String path, {
    void Function(int bytes)? received,
  }) async {
    fetched.add(path);
    if (failure case final failure?) throw failure;
    if (path == holdPath) await hold!.future;
    final bytes = files[path];
    if (bytes == null) throw HttpException('404', uri: Uri.parse(path));
    received?.call(bytes.length);
    return Uint8List.fromList(bytes);
  }

  @override
  void close() {}
}

String _sha(List<int> bytes) => sha256.convert(bytes).toString();

/// A mirror with a tiny Debian: a required package, apt and its need.
FakeMirror debianMirror({
  bool badIndexHash = false,
  bool badDeb = false,
  bool unsigned = false,
  bool realDebs = false,
}) {
  List<int> deb(String name) => realDebs
      ? ar({
          'data.tar': tar([
            ArchiveFile.bytes('./usr/share/$name', utf8.encode(name))
              ..mode = 0x1a4,
          ]),
        })
      : utf8.encode(name);
  final debs = {
    'pool/main/b/base-files_1_arm64.deb': deb('base-files'),
    'pool/main/a/apt_3_arm64.deb': deb('apt'),
    'pool/main/l/libc6_2_arm64.deb': deb('libc6'),
  };
  String entry(String name, String file, {String extra = ''}) {
    final bytes = debs[file]!;
    return 'Package: $name\nVersion: 1\n$extra'
        'Filename: $file\nSize: ${bytes.length}\nInstalled-Size: 2\n'
        'SHA256: ${badDeb && name == 'apt' ? '00' : _sha(bytes)}\n\n';
  }

  final packages = utf8.encode(
    entry(
          'base-files',
          'pool/main/b/base-files_1_arm64.deb',
          extra: 'Priority: required\n',
        ) +
        entry(
          'apt',
          'pool/main/a/apt_3_arm64.deb',
          extra: 'Depends: libc6 (>= 2)\n',
        ) +
        entry('libc6', 'pool/main/l/libc6_2_arm64.deb'),
  );
  final gz = GZipEncoder().encodeBytes(packages);
  final text =
      'Codename: trixie\nSHA256:\n'
      ' ${badIndexHash ? 'ff' : _sha(gz)} ${gz.length} '
      'main/binary-arm64/Packages.gz';
  // Signed as Debian signs it, with the tests' own key.
  final release = unsigned
      ? '-----BEGIN PGP SIGNED MESSAGE-----\nHash: SHA256\n\n$text\n'
            '-----BEGIN PGP SIGNATURE-----\nsig\n-----END PGP SIGNATURE-----\n'
      : clearsign(text);
  return FakeMirror({
    'dists/trixie/InRelease': utf8.encode(release),
    'dists/trixie/main/binary-arm64/Packages.gz': gz,
    ...debs,
  });
}

void main() {
  late Directory home;
  late LinuxFolders folders;

  setUp(() {
    home = Directory.systemTemp.createTempSync('otter_home');
    folders = LinuxFolders(home.path);
  });

  tearDown(() => home.deleteSync(recursive: true));

  DebianInstaller installer(FakeMirror mirror, {int free = 1 << 40}) =>
      DebianInstaller(
        folders: folders,
        architecture: 'arm64',
        proot: const ProotBinary('/nowhere/libproot.so'),
        mirror: mirror,
        trustedKeys: testKeys,
        freeSpace: (_) async => free,
      );

  test('architectures map from Android ABIs and machines', () {
    expect(debianArchitecture('arm64-v8a'), 'arm64');
    expect(debianArchitecture('aarch64'), 'arm64');
    expect(debianArchitecture('armeabi-v7a'), 'armhf');
    expect(debianArchitecture('x86_64'), 'amd64');
    expect(debianArchitecture('x86'), isNull);
    expect(mergedUsr('arm64'), ['bin', 'sbin', 'lib']);
    expect(mergedUsr('amd64'), containsAll(['lib64', 'lib32']));
  });

  test('the plan is the minimal base, from a checked index', () async {
    final mirror = debianMirror();
    final plan = await installer(mirror).plan();
    expect(mirror.fetched, [
      'dists/trixie/InRelease',
      'dists/trixie/main/binary-arm64/Packages.gz',
    ]);
    expect(plan.packages.map((p) => p.name), ['base-files', 'apt', 'libc6']);
    expect(plan.downloadBytes, 'base-files'.length + 'apt'.length + 5);
    expect(plan.installedBytes, 3 * 2 * 1024);
  });

  test('a package list not signed with a trusted key stops the plan, '
      'before anything else is fetched', () async {
    for (final (mirror, keys) in [
      (debianMirror(unsigned: true), testKeys),
      // Signed, but not by Debian.
      (debianMirror(), debianArchiveKeys),
    ]) {
      final other = DebianInstaller(
        folders: folders,
        architecture: 'arm64',
        proot: const ProotBinary('/nowhere/libproot.so'),
        mirror: mirror,
        trustedKeys: keys,
      );
      await expectLater(
        other.plan(),
        throwsA(
          isA<InstallFailed>().having(
            (e) => e.problem,
            'problem',
            InstallProblem.signature,
          ),
        ),
      );
      expect(mirror.fetched, ['dists/trixie/InRelease']);
    }
  });

  test('an index that fails its checksum stops the plan', () async {
    expect(
      installer(debianMirror(badIndexHash: true)).plan(),
      throwsA(isA<InstallFailed>()),
    );
  });

  test('a network failure says what the system reported', () async {
    final mirror = debianMirror()
      ..failure = const SocketException(
        'Failed host lookup',
        osError: OSError('No address associated with hostname', 7),
      );
    await expectLater(
      installer(mirror).plan(),
      throwsA(
        isA<InstallFailed>()
            .having(
              (e) => e.message,
              'message',
              contains("couldn't be reached"),
            )
            .having(
              (e) => e.details,
              'details',
              'No address associated with hostname',
            ),
      ),
    );
  });

  test('a missing architecture is explained', () async {
    final mirror = debianMirror();
    final other = DebianInstaller(
      folders: folders,
      architecture: 'riscv64',
      proot: const ProotBinary('/nowhere/libproot.so'),
      mirror: mirror,
      trustedKeys: testKeys,
    );
    expect(
      other.plan(),
      throwsA(
        isA<InstallFailed>().having(
          (e) => e.message,
          'message',
          contains('riscv64'),
        ),
      ),
    );
  });

  test('a package that fails its checksum stops the install and leaves '
      'nothing behind', () async {
    final mirror = debianMirror(badDeb: true);
    final debian = installer(mirror);
    final plan = await debian.plan();
    final steps = <InstallStep>[];
    await expectLater(
      debian.install(plan, onProgress: (p) => steps.add(p.step)),
      throwsA(
        isA<InstallFailed>().having(
          (e) => e.message,
          'message',
          contains('apt'),
        ),
      ),
    );
    expect(steps, contains(InstallStep.download));
    expect(Directory(folders.staging).existsSync(), isFalse);
    expect(Directory(folders.root).existsSync(), isFalse);
    expect(await debian.installed(), isNull);
  });

  test('a disk without room for the packages stops the install before '
      'anything is downloaded', () async {
    final mirror = debianMirror();
    final debian = installer(mirror, free: 20 * 1000 * 1000);
    final plan = await debian.plan();
    final needed =
        plan.downloadBytes + plan.installedBytes + DebianInstaller.spareBytes;
    await expectLater(
      debian.install(plan),
      throwsA(
        isA<InstallFailed>()
            .having((e) => e.problem, 'problem', InstallProblem.space)
            .having((e) => e.subject, 'subject', '$needed/20000000')
            .having(
              (e) => e.message,
              'message',
              "There isn't enough free space. Debian needs about 67 MB, "
                  'and 20 MB is free.',
            ),
      ),
    );
    expect(mirror.fetched, isNot(contains(startsWith('pool/'))));
    expect(Directory(folders.staging).existsSync(), isFalse);

    // Just enough room goes ahead.
    final roomy = installer(debianMirror(), free: needed);
    final steps = <InstallStep>[];
    await expectLater(
      roomy.install(plan, onProgress: (p) => steps.add(p.step)),
      throwsA(anything),
    );
    expect(steps, contains(InstallStep.download));
  });

  test('apt knows the packages from the start, with the lists that were '
      'downloaded already', () async {
    final mirror = debianMirror(realDebs: true);
    final commands = <List<String>>[];
    final debian = DebianInstaller(
      folders: folders,
      architecture: 'arm64',
      proot: const ProotBinary('/nowhere/libproot.so'),
      mirror: mirror,
      trustedKeys: testKeys,
      freeSpace: (_) async => null,
      start: (_, arguments, {workingDirectory, environment}) {
        commands.add(arguments);
        // Getting the last lists fails, as without a network.
        return Process.start(commands.length == 1 ? 'true' : 'false', const []);
      },
    );
    await debian.install(await debian.plan());

    final lists = '${folders.root}/var/lib/apt/lists';
    const main = 'deb.debian.org_debian_dists_trixie';
    expect(
      File('$lists/${main}_InRelease').readAsBytesSync(),
      mirror.files['dists/trixie/InRelease'],
    );
    expect(
      File('$lists/${main}_main_binary-arm64_Packages.gz').readAsBytesSync(),
      mirror.files['dists/trixie/main/binary-arm64/Packages.gz'],
    );
    final sources = File(
      '${folders.root}/etc/apt/sources.list.d/debian.sources',
    ).readAsStringSync();
    expect(sources, contains('URIs: http://deb.debian.org/debian\n'));
    expect(commands, hasLength(2));
    expect(commands.last, containsAllInOrder(['/usr/bin/apt-get', 'update']));
    expect(await debian.installed(), isNotNull);
  }, testOn: '!windows');

  group('the fixes since the release', () {
    late List<List<String>> commands;

    /// Debian, whose apt-get ends well unless the command holds [failing].
    DebianInstaller debian({String? failing}) {
      commands = [];
      return DebianInstaller(
        folders: folders,
        architecture: 'arm64',
        proot: const ProotBinary('/nowhere/libproot.so'),
        mirror: debianMirror(realDebs: true),
        trustedKeys: testKeys,
        freeSpace: (_) async => null,
        start: (_, arguments, {workingDirectory, environment}) {
          commands.add(arguments);
          return arguments.contains('--no-download')
              ? Process.start('sh', [
                  '-c',
                  'echo "Setting up libssl3t64:arm64 (3.5.1) ..."; '
                      'exit ${failing == '--no-download' ? 1 : 0}',
                ])
              : Process.start(
                  arguments.contains(failing) ? 'false' : 'true',
                  const [],
                );
        },
      );
    }

    test('are downloaded first, then installed', () async {
      final installer = debian();
      final subjects = <String>[];
      await installer.install(
        await installer.plan(),
        onProgress: (p) {
          if (p.step == InstallStep.finish) subjects.add(p.subject);
        },
      );
      expect(
        [for (final command in commands.skip(1)) command.last],
        ['update', 'upgrade', 'upgrade', 'clean'],
      );
      expect(commands[2], contains('--download-only'));
      expect(commands[3], contains('--no-download'));
      expect(subjects, contains('libssl3t64:arm64'));
      expect(await installer.installed(), isNotNull);
    });

    test('wait for a network that stays', () async {
      final installer = debian(failing: '--download-only');
      await installer.install(await installer.plan());
      expect(commands.last.last, 'clean');
      expect(
        commands.where((command) => command.contains('--no-download')),
        isEmpty,
      );
      expect(await installer.installed(), isNotNull);
    });

    test('that fail to install leave nothing half done', () async {
      final installer = debian(failing: '--no-download');
      await expectLater(
        installer.install(await installer.plan()),
        throwsA(
          isA<InstallFailed>()
              .having((e) => e.problem, 'problem', InstallProblem.setup)
              .having((e) => e.details, 'details', contains('libssl3t64')),
        ),
      );
      expect(Directory(folders.staging).existsSync(), isFalse);
      expect(await installer.installed(), isNull);
    });
  }, skip: Platform.isWindows);

  test('cancelling while downloading stops and cleans up', () async {
    final mirror = debianMirror()
      ..hold = Completer<void>()
      ..holdPath = 'pool/main/a/apt_3_arm64.deb';
    final debian = installer(mirror);
    final plan = await debian.plan();
    final cancel = InstallCancel();
    final install = debian.install(plan, cancel: cancel);
    await pumpEventQueue();
    cancel.cancel();
    mirror.hold!.complete();
    await expectLater(install, throwsA(isA<InstallCancelled>()));
    expect(Directory(folders.staging).existsSync(), isFalse);
  });

  test('the marker says what is installed, and remove takes it all', () async {
    final debian = installer(debianMirror());
    expect(await debian.installed(), isNull);
    Directory('${folders.root}/etc').createSync(recursive: true);
    Directory(folders.tmp).createSync(recursive: true);
    final info = DebianInfo(
      suite: 'trixie',
      architecture: 'arm64',
      installedAt: DateTime.utc(2026, 12, 18),
      packages: 90,
      installedBytes: 200 << 20,
    );
    File(folders.marker).writeAsStringSync(jsonEncode(info.toJson()));
    final read = (await debian.installed())!;
    expect(read.packages, 90);
    expect(read.installedAt, DateTime.utc(2026, 12, 18));
    File(folders.marker).writeAsStringSync('not json');
    expect(await debian.installed(), isNull);
    await debian.remove();
    expect(Directory(folders.root).existsSync(), isFalse);
    expect(Directory(folders.tmp).existsSync(), isFalse);
    expect(File(folders.marker).existsSync(), isFalse);
  });
}
