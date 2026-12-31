// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'updates_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class UpdatesLocalizationsVi extends UpdatesLocalizations {
  UpdatesLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get updatesPage => 'Cập nhật';

  @override
  String get updatesVersion => 'Phiên bản';

  @override
  String get updatesVersionKeywords =>
      'phiên bản cập nhật nâng cấp mới bản phát hành cài đặt tải về kiểm tra github thay đổi';

  @override
  String updatesHave(String version) {
    return 'Bạn đang dùng Otter $version.';
  }

  @override
  String get updatesChecking => 'Đang hỏi GitHub phiên bản mới nhất…';

  @override
  String updatesLatest(String version) {
    return 'Otter $version là phiên bản mới nhất.';
  }

  @override
  String updatesOut(String release, String version) {
    return 'Đã có Otter $release. Bạn đang dùng $version. Khi cài đặt, Otter và mọi thứ đang mở trong đó sẽ đóng lại. Ghi chú, tệp và cài đặt của bạn vẫn còn.';
  }

  @override
  String updatesOutByHand(String release, String version) {
    return 'Đã có Otter $release. Bạn đang dùng $version.';
  }

  @override
  String updatesDownloading(String release) {
    return 'Đang tải Otter $release. Bạn có thể tiếp tục dùng Otter trong lúc chờ.';
  }

  @override
  String get updatesVerifying => 'Đang kiểm tra bản tải về';

  @override
  String updatesConfirming(String release) {
    return 'Android đang hỏi có cài Otter $release không. Otter sẽ đóng lại để cài: nếu nó không tự mở lại, hãy mở lại nó. Lần đầu, Android còn yêu cầu bạn cho phép Otter cài ứng dụng.';
  }

  @override
  String get updatesCheckNow => 'Kiểm tra ngay';

  @override
  String get updatesInstall => 'Cài đặt';

  @override
  String get updatesStop => 'Dừng';

  @override
  String get updatesAskAgain => 'Hỏi lại';

  @override
  String get updatesTryAgain => 'Thử lại';

  @override
  String get updatesDownloadPage => 'Trang tải về';

  @override
  String updatesWhatsNew(String release) {
    return 'Có gì mới trong Otter $release';
  }

  @override
  String get updatesNoNotes => 'Phiên bản này không có ghi chú.';

  @override
  String get updatesChecks => 'Kiểm tra cập nhật';

  @override
  String get updatesChecksDetail =>
      'Mỗi ngày một lần, Otter hỏi GitHub phiên bản mới nhất. GitHub thấy địa chỉ mạng của bạn, như mọi trang web, và không biết gì khác về bạn. Otter chỉ cài đặt khi bạn đồng ý.';

  @override
  String updatesNoticeTitle(String release) {
    return 'Đã có Otter $release';
  }

  @override
  String get updatesNoticeBody =>
      'Xem có gì mới và lấy bản này trong Cài đặt → Cập nhật.';

  @override
  String get updatesProblemCheck =>
      'Không kết nối được GitHub. Hãy kiểm tra kết nối rồi thử lại.';

  @override
  String get updatesProblemDownload =>
      'Chưa tải xong. Hãy kiểm tra kết nối rồi thử lại: Otter sẽ tải tiếp từ chỗ đã dừng.';

  @override
  String get updatesProblemSpace =>
      'Không đủ dung lượng trống cho bản cập nhật.';

  @override
  String get updatesProblemChecksum =>
      'Bản tải về không khớp mã kiểm tra trên GitHub, nên Otter đã xóa nó. Chưa cài gì cả.';

  @override
  String get updatesProblemMissing =>
      'Phiên bản này chưa có tệp cho thiết bị này. Hãy thử lại sau.';

  @override
  String get updatesProblemInstall =>
      'Android chưa cài bản cập nhật. Hãy thử lại, hoặc lấy từ trang tải về.';
}
