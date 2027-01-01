// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'linux_apps_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class LinuxAppsLocalizationsVi extends LinuxAppsLocalizations {
  LinuxAppsLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String windowNotClosing(String name) {
    return '$name chưa đóng. Đóng thêm lần nữa để buộc thoát.';
  }

  @override
  String get windowKeyboard => 'Bàn phím ảo';

  @override
  String programStarting(String name) {
    return 'Đang mở $name…';
  }

  @override
  String programEnded(String name) {
    return '$name đã thoát mà không mở cửa sổ nào.';
  }

  @override
  String programRefused(String name) {
    return '$name không chạy bằng quyền root khi còn sandbox, mà mọi thứ trong Debian ở đây đều là root. Nếu vẫn muốn mở, xem Cài đặt → Linux → Chạy Chromium không có sandbox.';
  }

  @override
  String get filesNotShared =>
      'Debian chưa có thư mục này. Bật nó trong Cài đặt → Linux.';
}
