// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'android_apps_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AndroidAppsLocalizationsVi extends AndroidAppsLocalizations {
  AndroidAppsLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get androidPage => 'Ứng dụng Android';

  @override
  String get androidWindows => 'Ứng dụng trong cửa sổ';

  @override
  String get androidWindowsKeywords =>
      'ứng dụng android điện thoại cửa sổ adb trình trợ giúp shizuku';

  @override
  String get androidOn =>
      'Đang bật. Ứng dụng của điện thoại có trong trình khởi chạy, và mỗi ứng dụng mở trong một cửa sổ riêng.';

  @override
  String get androidOff =>
      'Đang tắt. Ứng dụng của điện thoại mở trên màn hình của điện thoại. Android chỉ cho phép hiện chúng trong cửa sổ qua một trình trợ giúp. Để khởi động nó mà không cần máy tính, hãy cài ứng dụng Shizuku và làm theo hướng dẫn trong đó: Otter sẽ tự tìm thấy. Hoặc bật gỡ lỗi USB, kết nối điện thoại với máy tính và chạy lệnh này trên máy tính. Trình trợ giúp kết thúc khi Otter đóng hoặc khi điện thoại khởi động lại.';

  @override
  String get androidStopped =>
      'Đang tắt. Ứng dụng của điện thoại mở trên màn hình của điện thoại. Hãy khởi động Shizuku, Otter sẽ hiện chúng trong cửa sổ. Mỗi lần điện thoại khởi động lại thì phải khởi động lại Shizuku.';

  @override
  String get androidAsk =>
      'Đang tắt. Ứng dụng của điện thoại mở trên màn hình của điện thoại. Shizuku có thể khởi động trình trợ giúp để hiện chúng trong cửa sổ, kể từ giờ mỗi khi bạn mở Otter.';

  @override
  String get androidRefused =>
      'Đang tắt. Ứng dụng của điện thoại mở trên màn hình của điện thoại. Shizuku có thể khởi động trình trợ giúp để hiện chúng trong cửa sổ, nhưng chưa được phép làm vậy cho Otter. Hãy bật Otter trong danh sách ứng dụng của Shizuku.';

  @override
  String get androidReady =>
      'Đang tắt. Ứng dụng của điện thoại mở trên màn hình của điện thoại. Trình trợ giúp để hiện chúng trong cửa sổ chưa chạy.';

  @override
  String get androidOpenShizuku => 'Mở Shizuku';

  @override
  String get androidUseShizuku => 'Dùng Shizuku';

  @override
  String get androidStart => 'Khởi động trình trợ giúp';

  @override
  String get androidUnsupported =>
      'Ứng dụng của điện thoại mở trên màn hình của điện thoại. Hiện chúng trong cửa sổ cần Android 13 trở lên.';

  @override
  String get androidCopy => 'Sao chép lệnh cho máy tính';

  @override
  String androidStarting(String name) {
    return 'Đang mở $name…';
  }

  @override
  String androidNotOpened(String name) {
    return 'Không mở được $name.';
  }

  @override
  String get androidHelperGone =>
      'Trình trợ giúp cho ứng dụng Android đã kết thúc. Hãy khởi động lại từ Cài đặt → Ứng dụng Android.';

  @override
  String get androidBack => 'Quay lại';

  @override
  String get androidToPhone => 'Chuyển sang màn hình điện thoại';
}
