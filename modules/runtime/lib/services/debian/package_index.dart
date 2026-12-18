import 'package:otter_runtime/services/debian/control.dart';

/// A package as Debian's `Packages` index describes it.
class DebianPackage {
  const DebianPackage({
    required this.name,
    required this.version,
    required this.filename,
    required this.size,
    required this.sha256,
    this.installedKiB = 0,
    this.priority = '',
    this.depends = const [],
    this.provides = const [],
  });

  /// Reads one paragraph of a `Packages` index, or null when it lacks the
  /// fields needed to fetch the package.
  static DebianPackage? fromControl(ControlParagraph p) {
    final name = p['Package'];
    final filename = p['Filename'];
    final sha256 = p['SHA256'];
    final size = int.tryParse(p['Size'] ?? '');
    if (name == null || filename == null || sha256 == null || size == null) {
      return null;
    }
    return DebianPackage(
      name: name,
      version: p['Version'] ?? '',
      filename: filename,
      size: size,
      sha256: sha256.toLowerCase(),
      installedKiB: int.tryParse(p['Installed-Size'] ?? '') ?? 0,
      priority: p['Priority'] ?? '',
      depends: [
        ...parseRelations(p['Pre-Depends']),
        ...parseRelations(p['Depends']),
      ],
      provides: [for (final group in parseRelations(p['Provides'])) ...group],
    );
  }

  final String name;
  final String version;

  /// Its path under the mirror's root, such as `pool/main/d/dpkg/...deb`.
  final String filename;

  /// Bytes to download.
  final int size;
  final String sha256;

  /// Space it takes once unpacked, in KiB.
  final int installedKiB;
  final String priority;

  /// What it needs: each entry lists alternatives, any one of which will do.
  final List<List<String>> depends;

  /// Virtual names it stands in for.
  final List<String> provides;

  @override
  String toString() => '$name $version';
}

/// The package names in a relation field such as `Depends`. Versions,
/// architecture lists, build profiles and `:any` qualifiers are dropped.
List<List<String>> parseRelations(String? field) {
  if (field == null || field.trim().isEmpty) return const [];
  final noise = RegExp(r'\([^)]*\)|\[[^\]]*\]|<[^>]*>');
  return [
    for (final group in field.replaceAll(noise, '').split(','))
      if (group.trim().isNotEmpty)
        [
          for (final alternative in group.split('|'))
            if (alternative.trim().isNotEmpty)
              alternative.trim().split(':').first,
        ],
  ];
}

/// A package a choice needed and the index doesn't have.
class MissingPackageException implements Exception {
  const MissingPackageException(this.names);

  final List<String> names;

  @override
  String toString() => 'Debian has no package for ${names.join(', ')}';
}

/// Every package in one `Packages` index, by name.
class PackageIndex {
  PackageIndex(Iterable<DebianPackage> packages) {
    for (final package in packages) {
      // The index can list a name twice; the first is what apt would pick.
      _byName.putIfAbsent(package.name, () => package);
      for (final virtual in package.provides) {
        (_providers[virtual] ??= []).add(package.name);
      }
    }
  }

  /// Reads a whole `Packages` file. Debian's is tens of megabytes, so only
  /// the fields a choice needs are kept.
  factory PackageIndex.parse(String text) {
    final packages = <DebianPackage>[];
    var fields = <String, String>{};
    void flush() {
      if (fields.isEmpty) return;
      if (DebianPackage.fromControl(fields) case final package?) {
        packages.add(package);
      }
      fields = {};
    }

    var at = 0;
    while (at < text.length) {
      var end = text.indexOf('\n', at);
      if (end < 0) end = text.length;
      final first = at < end ? text.codeUnitAt(at) : 10;
      if (first == 10 || first == 13 && end == at + 1) {
        flush();
      } else if (first != 32 && first != 9) {
        // None of the kept fields runs over more than one line.
        final colon = text.indexOf(':', at);
        if (colon > at && colon < end) {
          final name = text.substring(at, colon);
          if (_kept.contains(name)) {
            fields[name] = text.substring(colon + 1, end).trim();
          }
        }
      }
      at = end + 1;
    }
    flush();
    return PackageIndex(packages);
  }

  static const _kept = {
    'Package',
    'Version',
    'Filename',
    'Size',
    'SHA256',
    'Installed-Size',
    'Priority',
    'Depends',
    'Pre-Depends',
    'Provides',
  };

  final _byName = <String, DebianPackage>{};
  final _providers = <String, List<String>>{};

  int get length => _byName.length;

  DebianPackage? operator [](String name) => _byName[name];

  /// What debootstrap's minbase variant starts from: every required
  /// package, and apt.
  List<String> get minimalBase => [
    for (final package in _byName.values)
      if (package.priority == 'required') package.name,
    'apt',
  ];

  /// [roots] and everything they need, in a stable order. Of alternatives,
  /// one already chosen wins, then the first that exists; a virtual name
  /// goes to the first package that provides it.
  List<DebianPackage> resolve(Iterable<String> roots) {
    final chosen = <String, DebianPackage>{};
    final provided = <String>{};
    final missing = <String>[];
    final queue = <List<String>>[
      for (final root in roots) [root],
    ];
    bool satisfied(String name) =>
        chosen.containsKey(name) || provided.contains(name);
    DebianPackage? pick(String name) =>
        _byName[name] ?? _byName[_providers[name]?.firstOrNull];
    while (queue.isNotEmpty) {
      final alternatives = queue.removeAt(0);
      if (alternatives.any(satisfied)) continue;
      final package = alternatives.map(pick).nonNulls.firstOrNull;
      if (package == null) {
        missing.add(alternatives.join(' | '));
        continue;
      }
      chosen[package.name] = package;
      provided.addAll(package.provides);
      queue.addAll(package.depends);
    }
    if (missing.isNotEmpty) throw MissingPackageException(missing);
    return chosen.values.toList();
  }
}
