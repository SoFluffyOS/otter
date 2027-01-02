// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'otter_desktop_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class OtterDesktopLocalizationsVi extends OtterDesktopLocalizations {
  OtterDesktopLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appFiles => 'Tệp';

  @override
  String get appNotes => 'Ghi chú';

  @override
  String get appSettings => 'Cài đặt';

  @override
  String get appTerminal => 'Terminal';

  @override
  String get trayAbout => 'Giới thiệu Otter';

  @override
  String get trayTemporary => 'Cài đặt chỉ giữ trong phiên này';

  @override
  String get trayWriteFailed => 'Một số thay đổi chưa lưu được';

  @override
  String trayStatusLabel(String status) {
    return 'Otter. $status';
  }

  @override
  String get aboutLicenses => 'Giấy phép';

  @override
  String get aboutSettings => 'Cài đặt';

  @override
  String get aboutDone => 'Xong';

  @override
  String get aboutTagline => 'Bản xem thử màn hình nền cục bộ';

  @override
  String get aboutIntro =>
      'Xem tệp của bạn, chạy chương trình và viết ghi chú được lưu ngay khi bạn gõ.';

  @override
  String get aboutIntroMemory =>
      'Xem các tệp mẫu ngoại tuyến trong Tệp. Sửa một bản sao trong Ghi chú, hoặc bắt đầu bản nháp mới bằng nút dấu cộng. Khi bạn đóng ghi chú hoặc thoát Otter, nội dung sẽ bị xóa.';

  @override
  String get aboutStorageReady =>
      'Otter không tự gửi ghi chú, cài đặt hay bố cục cửa sổ của bạn đi đâu. Không cần tài khoản.';

  @override
  String get aboutStorageTemporary =>
      'Không dùng được bộ nhớ của thiết bị. Cài đặt và bố cục chỉ giữ trong phiên này.';

  @override
  String get aboutStorageWriteFailed => 'Một số thay đổi chưa lưu được.';

  @override
  String get aboutRetrySaving => 'Lưu lại';

  @override
  String get aboutLicense =>
      'Otter là phần mềm tự do theo Giấy phép Công cộng GNU, phiên bản 3. Các thành phần đi kèm giữ giấy phép riêng, có trong mục Giấy phép.';

  @override
  String get licensesTitle => 'Giấy phép';

  @override
  String get licensesClose => 'Đóng';

  @override
  String get licensesSearch => 'Tìm gói';

  @override
  String get licensesLoadFailed => 'Không tải được giấy phép';

  @override
  String get licensesLoading => 'Đang tải giấy phép';

  @override
  String get licensesNoMatch => 'Không có gói nào khớp';

  @override
  String get notesOpen => 'Mở ghi chú';

  @override
  String get notesNoOther => 'Không có ghi chú khác';

  @override
  String get notesSaved => 'Lưu khi bạn gõ';

  @override
  String notesSavedHint(String folder) {
    return 'Mỗi ghi chú là một tệp văn bản trong thư mục $folder ở Tệp.';
  }

  @override
  String get notesSavedFileHint =>
      'Nội dung bạn gõ được ghi vào chính tệp này. Hoàn tác sẽ đưa lại như cũ.';

  @override
  String get notesNotText =>
      'Ghi chú không mở được tệp này: tệp lớn hơn 500 KB hoặc không phải văn bản thuần.';

  @override
  String get notesNotSaved => 'Chưa lưu';

  @override
  String get notesNotSavedHint =>
      'Otter không ghi được ghi chú này. Hãy kiểm tra dung lượng trống.';

  @override
  String get notesNotSavedTitle => 'Ghi chú này chưa được lưu';

  @override
  String get notesNotSavedBody =>
      'Otter không ghi được. Hãy kiểm tra dung lượng trống, hoặc sao chép nội dung sang nơi khác. Đóng cửa sổ lần nữa sẽ bỏ các thay đổi.';

  @override
  String get notesWelcome =>
      'Chào mừng bạn đến với Otter\n\nViết ghi chú ở đây, hoặc mở một tệp văn bản trong Tệp để sửa. Mở ghi chú thứ hai bằng nút dấu cộng.\n\nKéo thanh tiêu đề để di chuyển cửa sổ. Kéo đến một cạnh để đặt nó cạnh cửa sổ khác.\n\nGhi chú được lưu ngay khi bạn gõ, dưới dạng tệp văn bản trong Tệp.';

  @override
  String get notesWelcomeMemory =>
      'Chào mừng bạn đến với Otter\n\nViết ghi chú ở đây, hoặc chọn Sửa bản sao trong Tệp để bắt đầu từ một tệp văn bản. Mở ghi chú thứ hai bằng nút dấu cộng.\n\nKéo thanh tiêu đề để di chuyển cửa sổ. Kéo đến một cạnh để đặt nó cạnh cửa sổ khác.\n\nBản nháp nằm trong bộ nhớ cho đến khi bạn đóng cửa sổ hoặc thoát Otter.';

  @override
  String get screenshotSaved => 'Đã lưu ảnh chụp màn hình';

  @override
  String get screenshotSavedBody => 'Nằm trong mục Ảnh, thư mục Screenshots.';

  @override
  String get screenshotFailed => 'Không lưu được ảnh chụp màn hình';

  @override
  String get screenshotFailedBody =>
      'Hãy kiểm tra dung lượng trống trên điện thoại.';

  @override
  String get storageTemporaryTitle => 'Cài đặt chỉ giữ đến khi bạn đóng Otter';

  @override
  String get storageTemporaryBody =>
      'Otter không mở được thiết lập đã lưu, nên thay đổi chỉ giữ trong phiên này.';

  @override
  String get storageWriteFailedTitle => 'Một số thay đổi chưa được lưu';

  @override
  String get storageWriteFailedBody =>
      'Otter tạm giữ chúng và sẽ thử lại khi bạn thay đổi lần tới.';

  @override
  String get storageTryAgain => 'Thử lại';

  @override
  String get filesSamples => 'Mẫu';

  @override
  String get filesThisPhone => 'Điện thoại này';

  @override
  String get filesAndroidApp => 'Ứng dụng Android…';

  @override
  String get filesNoAndroidApp =>
      'Không có ứng dụng nào trên điện thoại mở được tệp này';

  @override
  String get filesCantShare => 'Android không chia sẻ được các tệp này';

  @override
  String get filesSystemProgram => 'Chương trình của hệ thống';

  @override
  String get filesNoSystemProgram =>
      'Không có chương trình nào trên máy này mở được tệp này';

  @override
  String get filesHome => 'Thư mục nhà';

  @override
  String get installsChannel => 'Cài đặt và xử lý tệp';

  @override
  String get backupPage => 'Sao lưu';

  @override
  String get backupNotes => 'Sao lưu ghi chú và cài đặt';

  @override
  String get backupKeywords =>
      'tài khoản google đám mây bản sao khôi phục điện thoại mới chuyển cài lại';

  @override
  String get backupDetail =>
      'Khi đó Android sao chép chúng vào Tài khoản Google của bạn, hoặc thẳng sang điện thoại mới, miễn là tính năng sao lưu của Android đang bật. Debian, Windows và các tệp khác không được sao lưu. Tắt mục này không xóa bản sao đã có.';

  @override
  String get runningChannel => 'Chương trình đang chạy';

  @override
  String get runningTitle => 'Chương trình của bạn vẫn đang chạy';

  @override
  String get runningBody => 'Mở Otter để quay lại.';

  @override
  String get runningStayAwake => 'Giữ máy thức';

  @override
  String get runningAwakeBody =>
      'Tắt màn hình vẫn chạy tiếp, nhưng tốn pin hơn.';

  @override
  String get runningSleep => 'Cho máy ngủ';
}
