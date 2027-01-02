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
  String get terminalKeyLeft => 'Mũi tên trái';

  @override
  String get terminalKeyUp => 'Mũi tên lên';

  @override
  String get terminalKeyDown => 'Mũi tên xuống';

  @override
  String get terminalKeyRight => 'Mũi tên phải';

  @override
  String get terminalWholeWords => 'Gõ tiếng Việt';

  @override
  String get terminalMenu => 'Menu Terminal';

  @override
  String get terminalCopy => 'Sao chép';

  @override
  String get terminalPaste => 'Dán';

  @override
  String get terminalSelectAll => 'Chọn tất cả';

  @override
  String get terminalEnded => 'Shell đã kết thúc.';

  @override
  String terminalExitCode(String code) {
    return 'Shell đã kết thúc với mã $code.';
  }

  @override
  String terminalFailed(String reason) {
    return 'Không khởi động được shell: $reason';
  }

  @override
  String get terminalRestart => 'Bắt đầu lại';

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
    return 'Các gói được lấy nguyên vẹn từ $source, và mỗi gói giữ giấy phép riêng, có trong /usr/share/doc bên trong Debian. Otter chạy chúng bằng PRoot, phần mềm tự do theo GNU GPL, phiên bản 2. PRoot không phải là lớp bảo mật: chương trình cố ý có thể truy cập mọi thứ mà Otter truy cập được. Thư mục của thiết bị chỉ hiện bên trong khi bạn bật chúng. Debian tra tên miền qua $nameservers; sửa /etc/resolv.conf bên trong Debian để thay đổi. Terminal mở sau khi bạn đổi các cài đặt này sẽ dùng lựa chọn mới.';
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
  String get linuxShared => 'Thư mục của thiết bị trong Debian';

  @override
  String get linuxSharedKeywords =>
      'chia sẻ tệp bộ nhớ tải về tài liệu ảnh thẻ nhớ gắn';

  @override
  String linuxSharedBody(String folder) {
    return 'Các thư mục bạn bật sẽ hiện trong $folder. Khi đó chương trình trong Debian có thể đọc, thay đổi và xóa những gì ở trong đó, còn trình duyệt sẽ lưu file vào Tải xuống nếu thư mục này được bật. Terminal và chương trình đang mở sẽ chưa thấy thay đổi.';
  }

  @override
  String get linuxSharedNoAccess =>
      'Thư mục của điện thoại sẽ hiện ở đây khi Otter có quyền truy cập.';

  @override
  String get linuxSharedAllow => 'Cho phép truy cập';

  @override
  String get linuxWindows => 'Chương trình có cửa sổ';

  @override
  String get linuxWindowsKeywords =>
      'ứng dụng giao diện gtk wayland x11 xwayland âm thanh pulseaudio thư viện trình khởi chạy';

  @override
  String get linuxWindowsMissing =>
      'Chương trình Linux có cửa sổ mở thành cửa sổ của Otter, và những chương trình bạn cài sẽ hiện trong trình khởi chạy. Phần lớn cần GTK, biểu tượng và một phông chữ, chương trình cũ hơn cần máy chủ X Xwayland, và mọi chương trình cần PulseAudio để phát âm thanh. Otter cài chúng bằng apt từ máy chủ của Debian.';

  @override
  String get linuxWindowsInstall => 'Cài thư viện';

  @override
  String get linuxWindowsInstalling => 'Đang cài thư viện…';

  @override
  String get linuxWindowsInstalled =>
      'Đã cài thư viện. Chương trình bạn cài bằng apt trong Terminal, như mousepad, sẽ hiện trong trình khởi chạy.';

  @override
  String get linuxWindowsFailed => 'Chưa cài được thư viện. apt báo:';

  @override
  String get linuxSharp => 'Chương trình X11 sắc nét';

  @override
  String get linuxSharpKeywords =>
      'mờ nhòe chữ tỉ lệ dpi điểm ảnh nhỏ xwayland x11 cũ';

  @override
  String get linuxSharpBody =>
      'Chương trình viết cho X11 trông hơi mờ trên màn hình nét. Bật mục này thì chữ sẽ nét, nhưng biểu tượng có thể nhỏ lại, và chương trình không tự phóng to được sẽ trông nhỏ toàn bộ. Hãy đóng rồi mở lại những chương trình đang mở.';

  @override
  String get linuxGraphics => 'Vẽ 3D bằng chip đồ họa';

  @override
  String get linuxGraphicsKeywords =>
      'gpu opengl mesa virgl game nhanh mượt fps tốc độ tăng tốc webgl';

  @override
  String get linuxGraphicsBody =>
      'Game và các chương trình có hình 3D phức tạp có thể chạy nhanh gấp mấy lần. Chương trình đơn giản có thể chậm hơn một chút. Tính năng này còn mới: nếu chương trình hiển thị sai hoặc tự đóng, hãy tắt lại. Áp dụng cho các chương trình và Terminal bạn mở từ bây giờ.';

  @override
  String get linuxGraphicsFailed =>
      'Otter không dùng được chip đồ họa của máy này, nên chương trình Linux vẫn vẽ mà không có nó.';

  @override
  String get linuxMicrophone => 'Micro cho chương trình Linux';

  @override
  String get linuxMicrophoneKeywords =>
      'mic micro microphone ghi âm thu âm gọi điện đọc chính tả giọng nói quyền';

  @override
  String get linuxMicrophoneBody =>
      'Để gọi điện, đọc chính tả và ghi âm. Android sẽ hỏi bạn trước. Sau đó mọi chương trình trong Debian đều nghe được mà không hỏi lại, nên chỉ bật nếu bạn tin những gì mình đã cài. Otter chỉ mở micro khi có chương trình đang ghi, và hiện thông báo lúc đó.';

  @override
  String get linuxMicrophoneRefused =>
      'Android không cho Otter dùng micro. Để cho phép, mở trang của Otter trong cài đặt Android, chọn Quyền, rồi Micrô, sau đó bật lại mục này.';

  @override
  String get linuxMicrophoneOpen => 'Mở cài đặt Android';

  @override
  String get linuxMicrophoneTitle => 'Một chương trình Linux đang dùng micro';

  @override
  String get linuxMicrophoneNotice =>
      'Bấm vào đây để tắt micro cho chương trình Linux.';

  @override
  String get linuxSandbox => 'Chạy Chromium không có sandbox';

  @override
  String get linuxSandboxKeywords =>
      'chromium chrome electron trình duyệt root no-sandbox sandbox bảo mật falkon';

  @override
  String get linuxSandboxBody =>
      'Bình thường Chromium không mở được trong Debian, và nhiều app chat, trình soạn code dựa trên nó cũng vậy: chúng không chịu chạy bằng quyền root, mà ở đây mọi thứ đều chạy bằng root. Bật mục này thì chúng mở được, nhưng không còn sandbox ngăn trang web độc hại với phần còn lại. Một trang như vậy có thể đụng tới mọi thứ Otter đụng tới được, như ghi chú của bạn và các file Otter có quyền truy cập. Firefox không cần mục này. Áp dụng cho các chương trình và Terminal bạn mở từ bây giờ.';

  @override
  String get linuxLimit => 'Giới hạn của Android';

  @override
  String get linuxLimitKeywords =>
      'tiến trình con bị tắt bị đóng văng tùy chọn nhà phát triển phantom process killer';

  @override
  String linuxLimitBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tiến trình',
    );
    return 'Android chỉ cho các app chạy thêm tổng cộng $_temp0, mà riêng một trình duyệt có thể đã chiếm mười. Vượt quá số đó, Android sẽ tắt bớt, và chương trình Linux bị đóng mà chưa kịp lưu. Bạn có thể bỏ giới hạn này: trong Tùy chọn cho nhà phát triển, bật Tắt các mục hạn chế đối với tiến trình con. Nếu máy chưa có mục đó, vào Cài đặt → Giới thiệu về điện thoại rồi bấm Số bản dựng bảy lần.';
  }

  @override
  String get linuxLimitOpen => 'Mở Tùy chọn cho nhà phát triển';

  @override
  String get linuxLimitNearTitle => 'Đang mở nhiều chương trình';

  @override
  String get linuxLimitNearBody =>
      'Mở thêm nữa thì Android có thể tắt bớt chương trình, và phần chưa lưu sẽ mất. Bấm vào đây để bỏ giới hạn.';

  @override
  String get linuxLimitKilledTitle => 'Android đã tắt một chương trình Linux';

  @override
  String get linuxLimitKilledBody =>
      'Có quá nhiều chương trình đang mở, hoặc máy hết bộ nhớ. Bấm vào đây để xem cách bỏ giới hạn của Android.';

  @override
  String get linuxUpdates => 'Cập nhật cho Debian';

  @override
  String get linuxUpdatesKeywords =>
      'apt upgrade cập nhật bảo mật vá lỗi phiên bản mới';

  @override
  String get linuxUpdatesBody =>
      'Tải bản vá bảo mật và phiên bản mới của Debian cùng các chương trình bạn đã cài trong đó, giống lệnh apt upgrade trong Terminal.';

  @override
  String get linuxUpdate => 'Cập nhật Debian';

  @override
  String get linuxUpdatesDownloading => 'Đang tải bản cập nhật…';

  @override
  String get linuxUpdatesInstalling => 'Đang cài bản cập nhật…';

  @override
  String linuxUpdatesDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Đã cập nhật $count gói. Chương trình đang mở sẽ dùng bản mới khi bạn mở lại.',
      zero: 'Hiện không có bản cập nhật nào.',
    );
    return '$_temp0';
  }

  @override
  String get linuxUpdatesFailed => 'Chưa cập nhật được Debian. apt báo:';

  @override
  String get linuxUpdatesNotice => 'Đang cập nhật Debian';

  @override
  String get linuxNotice => 'Đang cài đặt Debian';

  @override
  String get terminalNotShared =>
      'Debian chưa có thư mục này. Bật nó trong Cài đặt → Linux.';
}
