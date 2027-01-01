// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'windows_apps_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class WindowsAppsLocalizationsVi extends WindowsAppsLocalizations {
  WindowsAppsLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get windowsExplorer => 'File Explorer';

  @override
  String get windowsNotepad => 'Notepad';

  @override
  String get windowsCommandPrompt => 'Command Prompt';

  @override
  String get windowsStarting => 'Đang khởi động Windows…';

  @override
  String windowsProgramStarting(String name) {
    return 'Đang mở $name…';
  }

  @override
  String windowsNoWindow(String name) {
    return '$name chưa mở cửa sổ nào. Có thể nó còn đang mở, hoặc không chạy được ở đây.';
  }

  @override
  String windowsNoProgram(String name) {
    return 'Windows không có chương trình nào mở được $name. Hãy cài một chương trình, hoặc mở tệp bằng ứng dụng trên điện thoại.';
  }

  @override
  String get windowsBadName =>
      'Windows không mở được tệp có tên như thế này. Tên không được chứa các ký tự như : và ?, cũng không được kết thúc bằng dấu chấm hay dấu cách. Hãy đổi tên trước.';

  @override
  String get windowsLost =>
      'Windows đã dừng. Hãy đóng cửa sổ này rồi mở lại chương trình.';

  @override
  String windowsMissing(String name, String file) {
    return '$name không mở được: Windows không có $file. Tệp này có thể đi kèm chương trình, hoặc đi kèm thứ mà chương trình cần cài trước.';
  }

  @override
  String windowsMissingRuntime(String name, String file, String size) {
    return '$name không mở được: Windows không có $file. Tệp này thuộc bộ Visual C++ runtime của Microsoft mà nhiều chương trình cần. Otter có thể tải nó từ Microsoft ($size) và cài đặt. Khi tiếp tục, bạn chấp nhận giấy phép của Microsoft cho bộ này.';
  }

  @override
  String get windowsRuntimeInstall => 'Cài đặt';

  @override
  String get windowsRuntimeDownloading => 'Đang tải Visual C++ runtime';

  @override
  String get windowsRuntimeInstalling =>
      'Đang cài đặt Visual C++ runtime. Việc này có thể mất một phút.';

  @override
  String windowsRepaired(String name) {
    return 'Đã cài đặt Visual C++ runtime. Hãy mở lại $name.';
  }

  @override
  String get windowsProblemRuntime =>
      'Trình cài đặt của Microsoft không cài được runtime.';

  @override
  String windowsMegabytes(String size) {
    return '$size MB';
  }

  @override
  String get windowsKeyboard => 'Bàn phím ảo';

  @override
  String get windowsPrograms => 'Chương trình Windows';

  @override
  String get windowsProgramsKeywords =>
      'windows exe chương trình ứng dụng microsoft cài đặt gỡ tải về dung lượng bộ nhớ pocketnt';

  @override
  String windowsIntro(
    String download,
    String needed,
    String installed,
    String terms,
  ) {
    return 'Chạy chương trình Windows, mỗi chương trình trong một cửa sổ của Otter. Otter tải Windows 11 tiếng Anh từ Microsoft: $download. Khi cài đặt cần $needed dung lượng trống, và sau đó Windows chiếm khoảng $installed. Khi tiếp tục, bạn chấp nhận điều khoản sử dụng Windows của Microsoft: $terms';
  }

  @override
  String get windowsInstall => 'Tải về và cài đặt';

  @override
  String windowsPaused(String done, String total) {
    return 'Đã tải $done trên $total. Nếu tiếp tục, Otter sẽ tải tiếp từ đó.';
  }

  @override
  String get windowsGoOn => 'Tiếp tục';

  @override
  String get windowsDiscard => 'Xóa phần đã tải';

  @override
  String get windowsDownloading =>
      'Đang tải Windows. Bạn có thể dùng ứng dụng khác trong lúc chờ.';

  @override
  String get windowsChecking => 'Đang kiểm tra tệp đã tải';

  @override
  String get windowsUnpacking =>
      'Đang giải nén Windows. Bạn có thể dùng ứng dụng khác trong lúc chờ.';

  @override
  String get windowsNotice => 'Đang cài đặt Windows';

  @override
  String windowsAmount(String done, String total) {
    return '$done trên $total';
  }

  @override
  String get windowsPause => 'Dừng';

  @override
  String windowsInstalled(String build, String date) {
    return 'Windows 11, bản dựng $build, cài đặt ngày $date. Các chương trình có trong trình khởi chạy.';
  }

  @override
  String get windowsRunning =>
      'Windows đang chạy. Nó tự dừng một lúc sau khi cửa sổ cuối cùng đóng lại.';

  @override
  String get windowsStop => 'Dừng Windows';

  @override
  String get windowsRemove => 'Gỡ Windows';

  @override
  String get windowsRemoving => 'Đang gỡ Windows…';

  @override
  String get windowsRemoveTitle => 'Gỡ Windows?';

  @override
  String get windowsRemoveBody =>
      'Mọi thứ bên trong Windows sẽ bị xóa, kể cả chương trình bạn đã cài và tệp trong các thư mục của nó. Chương trình Windows đang mở sẽ kết thúc mà không lưu.';

  @override
  String get windowsRemoveConfirm => 'Gỡ';

  @override
  String get windowsCancel => 'Hủy';

  @override
  String get windowsTryAgain => 'Thử lại';

  @override
  String get windowsDismiss => 'Đóng';

  @override
  String get windowsUnfit =>
      'Thiết bị này không chạy được chương trình Windows. Chúng cần trang bộ nhớ 4 KB, còn trang bộ nhớ của thiết bị này lớn hơn.';

  @override
  String get windowsAbout => 'Về Windows trong Otter';

  @override
  String get windowsAboutKeywords =>
      'giấy phép gpl mã nguồn pocketnt microsoft điều khoản quyền riêng tư';

  @override
  String windowsAboutBody(String host, String terms) {
    return 'Windows được lấy nguyên vẹn từ $host, máy chủ của chính Microsoft, và được kiểm tra trước khi dùng. Điều khoản của Microsoft áp dụng cho nó: $terms. Otter không do Microsoft làm ra hay chứng thực. Một bộ máy dựa trên PocketNT, phần mềm tự do theo GNU GPL, phiên bản 3, chạy các chương trình mà không cần máy ảo. Nó không phải là lớp bảo mật: chương trình Windows có thể đọc tệp riêng của Otter và dùng mạng. Chỉ chạy những chương trình bạn tin tưởng.';
  }

  @override
  String get windowsProblemUnreachable =>
      'Không kết nối được với máy chủ của Microsoft. Hãy kiểm tra kết nối rồi thử lại.';

  @override
  String get windowsProblemTimeout =>
      'Máy chủ của Microsoft ngừng phản hồi. Hãy kiểm tra kết nối rồi thử lại.';

  @override
  String get windowsProblemServer => 'Máy chủ của Microsoft báo lỗi.';

  @override
  String windowsProblemSpace(String needed, String free) {
    return 'Không đủ dung lượng trống. Cài đặt cần $needed, nhưng chỉ còn trống $free.';
  }

  @override
  String get windowsProblemChecksum =>
      'Tệp đã tải không phải là tệp của Microsoft, nên Otter đã xóa nó.';

  @override
  String get windowsProblemUnpack => 'Không giải nén được Windows.';

  @override
  String get windowsProblemRemove => 'Không gỡ được Windows.';

  @override
  String get windowsProblemUnexpected => 'Đã xảy ra lỗi.';

  @override
  String windowsGigabytes(String size) {
    return '$size GB';
  }
}
