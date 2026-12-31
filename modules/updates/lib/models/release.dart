import 'package:otter_updates/models/version.dart';

/// A file of a release.
typedef ReleaseFile = ({Uri url, int size});

/// A published version of Otter.
class OtterRelease {
  const OtterRelease({
    required this.version,
    required this.notes,
    required this.page,
    required this.files,
  });

  /// Reads a release as GitHub writes it, which is also how [toJson] keeps
  /// it. Null when what matters isn't there.
  static OtterRelease? fromJson(Object? json) {
    if (json is! Map) return null;
    final version = switch (json['tag_name']) {
      final String tag => OtterVersion.tryParse(tag),
      _ => null,
    };
    final page = _web(json['html_url']);
    if (version == null || page == null) return null;
    return OtterRelease(
      version: version,
      notes: switch (json['body']) {
        final String notes => notes,
        _ => '',
      },
      page: page,
      files: {
        if (json['assets'] case final List<Object?> assets)
          for (final asset in assets)
            if (asset case {
              'name': final String name,
              'browser_download_url': final String address,
              'size': final int size,
            })
              if (_web(address) case final url?) name: (url: url, size: size),
      },
    );
  }

  final OtterVersion version;

  /// What's new, in Markdown.
  final String notes;

  /// The release's page on GitHub.
  final Uri page;

  /// The release's files by their names.
  final Map<String, ReleaseFile> files;

  Map<String, Object?> toJson() => {
    'tag_name': '$version',
    'body': notes,
    'html_url': '$page',
    'assets': [
      for (final MapEntry(key: name, value: file) in files.entries)
        {
          'name': name,
          'browser_download_url': '${file.url}',
          'size': file.size,
        },
    ],
  };

  /// [address] if it's one of a web page: it's handed to the system to open.
  static Uri? _web(Object? address) {
    final url = address is String ? Uri.tryParse(address) : null;
    return url != null && (url.isScheme('https') || url.isScheme('http'))
        ? url
        : null;
  }
}

/// The checksum of the file [name] in [list], a `SHA256SUMS` as `sha256sum`
/// writes it, in lower-case digits.
String? checksumOf(String name, String list) {
  final line = RegExp(r'^([0-9a-fA-F]{64}) [ *](.+)$');
  for (final row in list.split('\n')) {
    final match = line.firstMatch(row.trimRight());
    if (match?.group(2) == name) return match!.group(1)!.toLowerCase();
  }
  return null;
}
