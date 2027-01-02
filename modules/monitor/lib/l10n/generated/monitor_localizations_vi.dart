// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'monitor_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class MonitorLocalizationsVi extends MonitorLocalizations {
  MonitorLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get monitorSection => 'Màn hình ngoài';

  @override
  String get monitorAutoOpen => 'Mở trên màn hình ngoài khi cắm vào';

  @override
  String get monitorAutoOpenKeywords =>
      'tự động hiển thị màn hình hdmi usb-c ngoài';

  @override
  String get monitorOwnWallpaper => 'Hình nền riêng cho màn hình ngoài';

  @override
  String get monitorOwnWallpaperKeywords =>
      'ảnh nền hình khác riêng màn hình ngoài';

  @override
  String get monitorNotAllowed =>
      'Điện thoại này không cho Otter hiện trên màn hình ngoài';

  @override
  String monitorGone(String name) {
    return '$name không còn kết nối';
  }

  @override
  String get monitorGoneUnnamed => 'Màn hình ngoài không còn kết nối';

  @override
  String get monitorUnpluggedDetail =>
      'Các cửa sổ của nó đã chuyển về điện thoại này.';

  @override
  String get monitorOk => 'OK';

  @override
  String get monitorLookAtPhone => 'Xem trên điện thoại';

  @override
  String get monitorLookAtPhoneDetail => 'Xong thì quay lại bàn di chuột.';

  @override
  String monitorShowingOn(String name) {
    return 'Otter đang hiện trên $name';
  }

  @override
  String get monitorShowingUnnamed => 'Otter đang hiện trên màn hình ngoài';

  @override
  String get monitorTouchpad => 'Bàn di chuột';

  @override
  String monitorAttached(String name) {
    return 'Đã cắm $name';
  }

  @override
  String get monitorOpenThere => 'Mở trên đó';

  @override
  String monitorMirrors(String name) {
    return '$name đang hiện giống điện thoại này';
  }

  @override
  String get monitorMirrorsDetail =>
      'Điện thoại này không cho ứng dụng mở trên đó.';

  @override
  String get touchpadPhoneIsTouchpad => 'Điện thoại của bạn là bàn di chuột';

  @override
  String get touchpadUsePhone => 'Dùng điện thoại';

  @override
  String touchpadStopShowing(String name) {
    return 'Dừng hiện trên $name';
  }

  @override
  String get touchpadStopShowingUnnamed => 'Dừng hiện trên màn hình ngoài';

  @override
  String touchpadFor(String name) {
    return 'Bàn di chuột cho $name';
  }

  @override
  String get touchpadForUnnamed => 'Bàn di chuột cho màn hình ngoài';

  @override
  String get touchpadHintTap =>
      'Vuốt để di chuyển con trỏ, chạm để nhấp, hai ngón để cuộn, giữ để nhấp chuột phải';

  @override
  String get touchpadHintButtons =>
      'Vuốt để di chuyển con trỏ, hai ngón để cuộn, giữ để nhấp chuột phải';

  @override
  String get touchpadGuideTap =>
      'Vuốt để di chuyển · Chạm để nhấp\nHai ngón để cuộn · Giữ để nhấp chuột phải';

  @override
  String get touchpadGuideButtons =>
      'Vuốt để di chuyển · Nhấp bằng các nút\nHai ngón để cuộn · Giữ để nhấp chuột phải';

  @override
  String get touchpadSearchApps => 'Tìm ứng dụng';

  @override
  String get touchpadNextWindow => 'Cửa sổ tiếp theo';

  @override
  String get touchpadKeyboard => 'Bàn phím';

  @override
  String get touchpadHideKeyboard => 'Ẩn bàn phím';

  @override
  String get touchpadNotifications => 'Thông báo';

  @override
  String get touchpadClick => 'Nhấp';

  @override
  String get touchpadRightClick => 'Nhấp chuột phải';

  @override
  String get touchpadSpeed => 'Tốc độ bàn di chuột';

  @override
  String get touchpadSpeedKeywords => 'con trỏ chuột độ nhạy';

  @override
  String get touchpadSpeedSlowest => 'Chậm nhất';

  @override
  String get touchpadSpeedSlow => 'Chậm';

  @override
  String get touchpadSpeedNormal => 'Bình thường';

  @override
  String get touchpadSpeedFast => 'Nhanh';

  @override
  String get touchpadSpeedFastest => 'Nhanh nhất';

  @override
  String get touchpadNaturalScroll => 'Cuộn tự nhiên';

  @override
  String get touchpadNaturalScrollKeywords =>
      'bàn di chuột hai ngón đảo ngược hướng nội dung';

  @override
  String get touchpadTapToClick => 'Chạm để nhấp';

  @override
  String get touchpadTapToClickKeywords => 'bàn di chuột chạm nút nhấp';

  @override
  String get touchpadDarken => 'Làm tối điện thoại khi không chạm vào';

  @override
  String get touchpadDarkenKeywords =>
      'bàn di chuột màn hình tắt tối đen pin lưu ảnh oled';

  @override
  String get touchpadKeyLeft => 'Trái';

  @override
  String get touchpadKeyUp => 'Lên';

  @override
  String get touchpadKeyDown => 'Xuống';

  @override
  String get touchpadKeyRight => 'Phải';

  @override
  String get touchpadKeyBackspace => 'Backspace';

  @override
  String get touchpadKeyEnter => 'Enter';

  @override
  String get touchpadKeySelectAll => 'Chọn tất cả';

  @override
  String get touchpadKeyCopy => 'Sao chép';

  @override
  String get touchpadKeyPaste => 'Dán';

  @override
  String get touchpadKeyUndo => 'Hoàn tác';
}
