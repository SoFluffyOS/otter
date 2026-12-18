// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'runtime_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class RuntimeLocalizationsVi extends RuntimeLocalizations {
  RuntimeLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get terminalNativeAndroid => 'công cụ sẵn có của Android';

  @override
  String get terminalNativeWindows => 'dấu nhắc lệnh của Windows';

  @override
  String get terminalNativeOther => 'shell của máy tính này';

  @override
  String get terminalNoRuntime => 'không có gì';

  @override
  String get terminalUnavailableBrowser =>
      'Terminal cần Otter trên điện thoại hoặc máy tính. Trình duyệt không chạy được lệnh.';

  @override
  String get terminalDebianMissing => 'Chưa cài đặt Debian.';

  @override
  String terminalIntroHome(String runtime) {
    return 'Lệnh chạy bằng $runtime, bắt đầu trong thư mục chính của nó, /root. Chưa hỗ trợ chương trình cần bạn gõ thêm dữ liệu.\n\nPhím Lên và Xuống gọi lại lệnh đã chạy. Ctrl + C dừng lệnh, Ctrl + L xóa màn hình.';
  }

  @override
  String terminalIntroOtter(String runtime) {
    return 'Lệnh chạy bằng $runtime, bắt đầu trong thư mục riêng của Otter. Chưa hỗ trợ chương trình cần bạn gõ thêm dữ liệu.\n\nPhím Lên và Xuống gọi lại lệnh đã chạy. Ctrl + C dừng lệnh, Ctrl + L xóa màn hình.';
  }

  @override
  String get terminalRunning => 'Đang chạy…';

  @override
  String get terminalTypeCommand => 'Nhập lệnh';

  @override
  String get terminalStop => 'Dừng (Ctrl+C)';

  @override
  String get terminalClear => 'Xóa (Ctrl+L)';

  @override
  String terminalDroppedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '… $count dòng trước đó không được giữ',
    );
    return '$_temp0';
  }

  @override
  String get terminalStopped => 'Đã dừng';

  @override
  String terminalExitCode(String code) {
    return 'Kết thúc với mã $code';
  }

  @override
  String get linuxDebianKeywords =>
      'linux debian proot apt gói cài đặt gỡ tải về dung lượng bộ nhớ';

  @override
  String get linuxTerminalUses => 'Terminal dùng';

  @override
  String get linuxTerminalUsesKeywords =>
      'môi trường shell thiết bị công cụ toybox debian';

  @override
  String get linuxAbout => 'Về Debian trong Otter';

  @override
  String get linuxAboutKeywords =>
      'giấy phép gpl mã nguồn proot dns máy chủ tên quyền riêng tư';

  @override
  String linuxAboutBody(String source, String nameservers) {
    return 'Các gói được lấy nguyên vẹn từ $source, và mỗi gói giữ giấy phép riêng, có trong /usr/share/doc bên trong Debian. Otter chạy chúng bằng PRoot, phần mềm tự do theo GNU GPL, phiên bản 2. PRoot không phải là lớp bảo mật: chương trình trong Debian có thể đọc tệp riêng của Otter. Bộ nhớ dùng chung của bạn không hiện bên trong. Debian tra tên miền qua $nameservers; sửa /etc/resolv.conf bên trong Debian để thay đổi. Terminal mở sau khi bạn đổi các cài đặt này sẽ dùng lựa chọn mới.';
  }

  @override
  String get linuxIntro =>
      'Chạy chương trình Linux và cài thêm bằng apt trong Terminal. Otter tải Debian 13 từ máy chủ của chính Debian và chạy mà không cần quyền root. Chưa có gì được tải về cho đến khi bạn tiếp tục.';

  @override
  String get linuxCheckSize => 'Xem dung lượng tải về';

  @override
  String get linuxReadingList => 'Đang đọc danh sách gói của Debian…';

  @override
  String get linuxCancel => 'Hủy';

  @override
  String linuxPlan(int count, String download, String installed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count gói: tải về $download, chiếm khoảng $installed trên thiết bị này.',
    );
    return '$_temp0';
  }

  @override
  String get linuxInstall => 'Cài đặt Debian';

  @override
  String linuxInstalled(
    int count,
    String release,
    String architecture,
    String date,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$release cho $architecture, cài đặt ngày $date với $count gói. Dùng apt trong Terminal để cài thêm.',
    );
    return '$_temp0';
  }

  @override
  String get linuxRemove => 'Gỡ Debian';

  @override
  String get linuxRemoving => 'Đang gỡ Debian…';

  @override
  String get linuxTryRemovingAgain => 'Thử gỡ lại';

  @override
  String get linuxTryAgain => 'Thử lại';

  @override
  String get linuxDismiss => 'Đóng';

  @override
  String get linuxStepPackageList => 'Đang đọc danh sách gói';

  @override
  String get linuxStepDownload => 'Đang tải về';

  @override
  String get linuxStepUnpack => 'Đang giải nén';

  @override
  String get linuxStepConfigure => 'Đang thiết lập';

  @override
  String get linuxStepFinish => 'Đang hoàn tất';

  @override
  String linuxStepPercent(String step, String percent) {
    return '$step, $percent %';
  }

  @override
  String get linuxActivityStarting => 'Đang bắt đầu';

  @override
  String linuxActivityDownloadingFrom(String mirror) {
    return 'Đang tải về từ $mirror';
  }

  @override
  String linuxActivityDownloading(String package) {
    return 'Đang tải $package';
  }

  @override
  String linuxActivityUnpacking(String package) {
    return 'Đang giải nén $package';
  }

  @override
  String linuxActivitySettingUp(String package) {
    return 'Đang thiết lập $package';
  }

  @override
  String get linuxActivityFinishing => 'Đang hoàn tất';

  @override
  String get linuxRemoveTitle => 'Gỡ Debian?';

  @override
  String get linuxRemoveConfirm => 'Gỡ';

  @override
  String get linuxRemoveBody =>
      'Mọi thứ bên trong Debian sẽ bị xóa, kể cả chương trình bạn đã cài thêm và tệp trong các thư mục của nó. Các Terminal đang dùng Debian sẽ ngừng hoạt động.';

  @override
  String linuxMegabytes(String size) {
    return '$size MB';
  }

  @override
  String get linuxProblemUnreachable =>
      'Không kết nối được với máy chủ của Debian. Hãy kiểm tra kết nối rồi thử lại.';

  @override
  String get linuxProblemTimeout =>
      'Máy chủ của Debian ngừng phản hồi. Hãy kiểm tra kết nối rồi thử lại.';

  @override
  String get linuxProblemServerError => 'Máy chủ của Debian báo lỗi.';

  @override
  String linuxProblemNoPackages(String architecture) {
    return 'Máy chủ này không có gói Debian cho $architecture.';
  }

  @override
  String linuxProblemSpace(String size, String free) {
    return 'Không đủ dung lượng trống. Debian cần khoảng $size, nhưng chỉ còn trống $free.';
  }

  @override
  String get linuxProblemSignature =>
      'Danh sách gói của Debian không có chữ ký bằng khóa của Debian, nên Otter không dùng nó.';

  @override
  String linuxProblemChecksum(String file) {
    return 'Một tệp từ Debian không khớp mã kiểm tra: $file';
  }

  @override
  String linuxProblemUnpack(String package) {
    return 'Không giải nén được $package.';
  }

  @override
  String linuxProblemSetup(String code) {
    return 'Thiết lập Debian không thành công (mã thoát $code).';
  }

  @override
  String linuxProblemMissingPackage(String names) {
    return 'Debian không có gói $names.';
  }

  @override
  String get linuxProblemRemove => 'Không gỡ được Debian.';

  @override
  String get linuxProblemUnexpected => 'Đã xảy ra lỗi.';

  @override
  String get linuxWindows => 'Chương trình có cửa sổ';

  @override
  String get linuxWindowsKeywords =>
      'ứng dụng giao diện gtk wayland x11 xwayland thư viện trình khởi chạy';

  @override
  String get linuxWindowsMissing =>
      'Chương trình Linux có cửa sổ mở thành cửa sổ của Otter, và những chương trình bạn cài sẽ hiện trong trình khởi chạy. Phần lớn cần GTK, biểu tượng và một phông chữ, còn chương trình cũ hơn cần máy chủ X Xwayland. Otter cài chúng bằng apt từ máy chủ của Debian.';

  @override
  String get linuxWindowsInstall => 'Cài thư viện';

  @override
  String get linuxWindowsInstalling => 'Đang cài thư viện…';

  @override
  String get linuxWindowsInstalled =>
      'Đã cài thư viện. Chương trình bạn cài bằng apt trong Terminal, như mousepad, sẽ hiện trong trình khởi chạy.';

  @override
  String get linuxWindowsFailed => 'Chưa cài được thư viện. apt báo:';
}
