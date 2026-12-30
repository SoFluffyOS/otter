/// A Windows that Microsoft offers for download, as one file that holds
/// several editions.
class WindowsImage {
  const WindowsImage({
    required this.url,
    required this.size,
    required this.sha256,
    required this.build,
    required this.unpacked,
  });

  /// On Microsoft's own server, which gives it without encryption only. So
  /// nothing of it is used before all of it matched [sha256].
  final String url;
  final int size;
  final String sha256;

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
    build: '26300',
    unpacked: 6100000000,
  );
}
