/// A Windows that Microsoft offers for download, as one file that holds
/// several editions.
class WindowsImage {
  const WindowsImage({
    required this.url,
    required this.size,
    required this.sha256,
    required this.download,
    required this.pieces,
    required this.build,
    required this.unpacked,
  });

  /// On Microsoft's own server, which gives it without encryption only. So
  /// no piece of it is used before it matched its hash in [pieces].
  final String url;
  final int size;

  /// The SHA-256 of all of it, as Microsoft tells it.
  final String sha256;

  /// About how many bytes Otter downloads of it: the pieces with files that
  /// it uses.
  final int download;

  /// The asset with the SHA-256 of each piece, 32 bytes for one. Made by
  /// `tool/image_pieces.dart` from an image that matches [sha256].
  final String pieces;

  /// How large a piece is. The last one is what is left.
  static const pieceSize = 4 << 20;

  /// Windows' build number.
  final String build;

  /// About how many bytes Windows takes once unpacked.
  final int unpacked;

  /// The host the image comes from.
  String get host => Uri.parse(url).host;

  /// What Microsoft asks of who uses Windows.
  static const terms = 'https://www.microsoft.com/useterms';

  /// Windows 11 for ARM in English, the one the engine was made for.
  static const english = WindowsImage(
    url:
        'http://dl.delivery.mp.microsoft.com/filestreamingservice/files/'
        'a59019b7-e04b-4a43-8182-4b30dbd9e1f2/'
        '26300.10251.261209-2346.26h2_ge_release_svc_refresh_'
        'CLIENTCONSUMER_RET_A64FRE_en-us.esd',
    size: 6439436127,
    sha256: '72a1aa95966f4b077f97a048dcdbdc09166a9bb0b8a43effd384f3976783c77a',
    download: 4546625536,
    pieces:
        'packages/otter_windows_apps/assets/windows-26300.10251-en-us.pieces',
    build: '26300',
    unpacked: 6100000000,
  );
}
