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
      'Xem các tệp mẫu ngoại tuyến trong Tệp. Sửa một bản sao trong Ghi chú, hoặc bắt đầu bản nháp mới bằng nút dấu cộng. Khi bạn đóng ghi chú hoặc thoát Otter, nội dung sẽ bị xóa.';

  @override
  String get aboutStorageReady =>
      'Tùy chọn và bố cục cửa sổ đã lưu nằm trên thiết bị này. Bạn không cần tài khoản.';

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
  String get notesWelcome =>
      'Chào mừng bạn đến với Otter\n\nViết ghi chú ở đây, hoặc chọn Sửa bản sao trong Tệp để bắt đầu từ một tệp văn bản. Mở ghi chú thứ hai bằng nút dấu cộng.\n\nKéo thanh tiêu đề để di chuyển cửa sổ. Kéo đến một cạnh để đặt nó cạnh cửa sổ khác.\n\nBản nháp nằm trong bộ nhớ cho đến khi bạn đóng cửa sổ hoặc thoát Otter.';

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
  String get filesHome => 'Thư mục nhà';

  @override
  String get installsChannel => 'Cài đặt chương trình';
}
