<p align="center">
  <img src="apps/otter/assets/otter.png" alt="Otter" width="128" height="128">
</p>

<h1 align="center">Otter: Pocket Desktop</h1>

<p align="center">
  <b>Cả cái desktop trong túi quần. Cửa sổ, file và Linux thật, ngay trên điện thoại, không cần mạng.</b>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="License: GPL-3.0"></a>
  <a href="https://github.com/sponsors/simonpham"><img src="https://img.shields.io/badge/sponsor-%E2%9D%A4-db61a2" alt="Sponsor"></a>
</p>

<p align="center">
  <a href="README.md">English</a> | Tiếng Việt | <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <a href="https://github.com/SoFluffyOS/otter/issues/1"><img src="https://github.com/user-attachments/assets/79ac1ca0-7e4c-42b3-89b1-bc61f822d53b" alt="Desktop của Otter trên Pixel 7: Lumide và GIMP của Linux, Paint và Command Prompt của Windows, cùng app Cài đặt của Android, mỗi app một cửa sổ" width="100%"></a>
</p>

Chào mọi người 👋

Điện thoại của bạn giờ mạnh ngang laptop vài năm trước, vậy mà vẫn chỉ xài được từng app một. Cắm ra màn hình ngoài thì đa số máy cũng chỉ chiếu lại y chang cái điện thoại, to hơn.

**Otter** biến điện thoại Android thành một cái desktop: cửa sổ xếp chồng lên nhau, dock, quản lý file, terminal và Debian Linux, chạy ngay trên màn hình điện thoại hoặc trên màn hình ngoài. Cũng app này chạy được trong cửa sổ trên Windows, Linux, và trên trình duyệt.

- 🪟 **Desktop đúng nghĩa.** Kéo thả, chia đôi, đổi kích thước cửa sổ, có dock, danh sách app, thông báo và phím tắt.
- 🐧 **Có sẵn Linux.** Cài Debian mất khoảng một phút, rồi cần gì thì `apt install`. Không cần root máy.
- 🙅 **Không cần mạng vẫn chạy. Không tài khoản. Không theo dõi.** Otter chỉ lên mạng để tải Debian hoặc Windows khi bạn bảo nó tải, và mỗi ngày một lần để xem có bản Otter mới chưa. Không thích thì tắt được.

> 🧪 **Tình trạng: bản beta đầu tiên.** Vẫn còn lỗi vặt, nhất là phần chương trình Windows và app Android. Mình test trên Pixel 7.

📸 **[Xem ảnh chụp](https://github.com/SoFluffyOS/otter/issues/1)** · 🔨 **[Mình đang làm gì](https://github.com/SoFluffyOS/otter/issues?q=is%3Aissue+is%3Aopen+label%3Awip)** · 🗺️ **[Sắp tới có gì](https://github.com/SoFluffyOS/otter/issues)**

Docs hiện chỉ có tiếng Anh. Otter thì có tiếng Việt, nên tên menu trong bài này là tên bạn thấy trong app.

## 📦 Cài đặt

Tải bản mới nhất ở **[Releases](https://github.com/SoFluffyOS/otter/releases)**.

- **Android** 7 trở lên, máy ARM 64-bit: mở `Otter-android.apk` trên điện thoại, Android hỏi thì cho phép trình duyệt hoặc app quản lý file cài ứng dụng.
- **Windows**: giải nén rồi chạy `otter.exe`. File chưa được ký nên Windows có thể cảnh báo trước.
- **Linux**: giải nén file tar rồi chạy `otter`.

Checksum nằm trong file `SHA256SUMS` kèm theo.

Mỗi ngày một lần, Otter xem có bản mới chưa và báo cho bạn trong phần thông báo. **Cài đặt → Cập nhật** cho biết có gì mới. Trên Android thì cài luôn được, đè lên bản cũ nên ghi chú, file và cài đặt của bạn vẫn còn. Trên Windows và Linux thì nó dẫn bạn tới trang tải về.

## ✨ Làm được những gì

### 🪟 Desktop

- Nắm thanh tiêu đề để kéo cửa sổ. Kéo sát mép màn hình để chia đôi, bấm đúp thanh tiêu đề để phóng to, hoặc dùng menu **…**. Hai cửa sổ nằm cạnh nhau thì kéo đường ranh ở giữa, cả hai cùng đổi kích thước. Màn hình rộng thì kéo xuống mép dưới để xếp ba cửa sổ thành một hàng.
- Cửa sổ là các khối bo tròn trên nền kính, góc trong góc ngoài ăn khớp như trên Mac. Vào **Cài đặt → Giao diện** để chỉnh độ bo góc, khoảng cách, hoặc tắt hiệu ứng kính và các khối.
- Dock có dấu chấm dưới mỗi app đang mở. Kéo thanh **Dấu ứng dụng đang mở** thì dấu chấm của app đang dùng dài ra thành một vạch.
- Bấm vào app đang dùng trên dock để thu nhỏ, bấm lần nữa để mở lại. Chuột phải hoặc nhấn giữ vào hình nền, thanh tiêu đề hay dock để xem thêm tùy chọn.
- Ẩn dock đi cũng được, muốn hiện lại thì dùng thanh nhỏ ở cạnh dưới màn hình.
- Mỗi việc một desktop: chọn **Màn hình nền mới** trong menu của hình nền, hoặc **Chuyển sang màn hình nền mới** trong menu **…** của cửa sổ. Khi có từ hai desktop, con số trên dock dùng để chuyển qua lại, thêm mới hoặc đóng desktop hiện tại.
- Muốn video hay máy tính bỏ túi luôn nằm trên cửa sổ đang làm việc: chọn **Luôn ở trên cùng** trong menu **…** của nó.
- Khi bàn phím ảo bật lên, các cửa sổ tự co lại và vẫn giữ khoảng cách, không bị bàn phím che.
- Lấy ảnh của bạn làm hình nền: **Cài đặt → Giao diện → Ảnh**, hoặc **Đặt làm hình nền** khi xem ảnh trong Tệp. **Lấp đầy** thì cắt ảnh cho kín màn hình, **Vừa màn hình** thì hiện đủ cả ảnh.
- Muốn màn hình ngoài có hình nền khác? Bật **Cài đặt → Màn hình ngoài → Hình nền riêng cho màn hình ngoài**, rồi chọn hình nền ngay trên đó.
- **Cài đặt → Dock và cửa sổ → Lưu bố cục** nhớ các app đang mở và vị trí của chúng. Bật **Mở bố cục đã lưu khi khởi động** để lần sau mở lại y như cũ.

### 📁 Tệp

- Xem bộ nhớ máy và thẻ nhớ, sau khi bạn bấm **Cho phép truy cập** và cấp cho Otter quyền truy cập mọi file. Trên Windows và Linux là thư mục home, các thư mục quen thuộc trong đó và mọi ổ đĩa.
- Có tab, copy, di chuyển, đổi tên, thùng rác và hoàn tác.
- **Ctrl + F** tìm trong thư mục đang mở và cả các thư mục con.
- Bấm đúp file ZIP, 7z, `.tar.gz` hoặc `.tar.xz` để giải nén ra ngay bên cạnh. Chọn vài mục rồi bấm **Nén thành tệp ZIP** trong menu để tạo file ZIP.
- Xem trước file. File text và code mở bằng Ghi chú, sửa gì là lưu thẳng vào file đó. Các loại khác mở bằng app mà hệ thống chọn.
- Chọn file rồi bấm **Chia sẻ…** trong menu để gửi sang app Android khác. Muốn mở file bằng app Android thì chọn **Mở bằng → Ứng dụng Android…**.
- Trên trình duyệt, Tệp chỉ có vài file mẫu để xem.

### 📝 Ghi chú

- Dòng đầu tiên của ghi chú là tiêu đề. Bấm dấu cộng để tạo ghi chú mới.
- Hoàn tác, làm lại và cỡ chữ áp dụng cho ghi chú đang mở.
- Gõ tới đâu lưu tới đó. Lần sau mở lên là thấy ghi chú gần nhất, các ghi chú khác nằm trong nút hình hai trang giấy.
- Mỗi ghi chú là một file text, đặt tên theo dòng đầu: trên điện thoại nằm trong **Tệp → Otter → Notes**, trên Windows và Linux nằm trong thư mục **Otter Notes** ở Documents. Mở file đó trong Tệp là vào thẳng Ghi chú.
- Trên điện thoại, gỡ Otter là mất luôn ghi chú, nên muốn giữ cái nào thì copy ra bộ nhớ máy trước. Bạn cũng có thể vào **Cài đặt → Sao lưu** để Android backup giúp.
- Trên trình duyệt, ghi chú chỉ nằm trong RAM: đóng là mất.

### 💻 Terminal và Linux

- **Terminal** mở shell có sẵn của máy: toybox của Android trên điện thoại, shell của bạn trên Linux, Command Prompt trên Windows.
- Các chương trình chiếm cả cửa sổ như `vim`, `top` đều chạy được, có màu, và nhập liệu bình thường. Shell thoát thì bấm **Bắt đầu lại** để mở cái mới trong cùng cửa sổ.
- Trên màn hình cảm ứng, dưới Terminal có thêm một hàng phím mà bàn phím ảo không có: Esc, Tab, Ctrl và các phím mũi tên. Phím cuối cùng để dán, hoặc để copy khi đang chọn chữ. Bấm Ctrl rồi bấm phím khác là ra Ctrl + phím đó. Bật phím **ấ** để gõ tiếng Việt bằng Telex. Dùng chuột thì bấm chuột phải để copy và dán.
- Đóng cửa sổ là tắt luôn những gì đang chạy trong đó.
- **Cài đặt → Linux** cài Debian 13 cho Terminal. **Xem dung lượng tải về** cho biết tốn bao nhiêu: tải khoảng 31 MB, cài xong chiếm 145 MB. **Cài đặt Debian** tải gói gốc của Debian từ deb.debian.org, đối chiếu checksum từng gói rồi cài, có hiện tiến trình và có nút **Hủy**. Cuối cùng Otter cài luôn các bản vá bảo mật ra sau đó, tải thêm vài MB. Về sau bấm **Cập nhật Debian** ở đó để lấy bản mới, cho cả những chương trình bạn đã cài. Trên Pixel 7 mất khoảng một phút.
- Từ đó, Terminal mở mới sẽ chạy Debian với quyền root, bắt đầu ở `/root`, cài thêm gì thì dùng `apt`. Muốn Terminal mở mới quay về công cụ sẵn có của máy thì đổi ở **Terminal dùng**. **Gỡ Debian** xóa sạch mọi thứ trong đó.
- **Cài đặt → Linux → Vẽ 3D bằng chip đồ họa** cho chương trình Linux vẽ bằng OpenGL 3.3 trên chính chip của điện thoại. Mặc định là tắt, vì mới chỉ thử trên Pixel 7.
- Chromium, cùng các app chat và trình soạn code dựa trên nó, không chịu chạy bằng quyền root khi còn sandbox, mà mọi thứ trong Debian ở đây đều là root. Bật **Cài đặt → Linux → Chạy Chromium không có sandbox** thì chúng mở được. Mặc định là tắt, vì khi bật, một trang web độc hại có thể đụng tới mọi thứ Otter đụng tới được. Firefox không cần mục này.
- Khi có hơn 32 tiến trình, Android sẽ tắt bớt chương trình của app, mà riêng một trình duyệt có thể đã chiếm mười. Otter báo trước khi tới mức đó, và **Cài đặt → Linux → Giới hạn của Android** chỉ cách bỏ giới hạn này.
- Bản Android kèm sẵn PRoot từ [third_party/proot](third_party/proot), có cả source và script build. Trên Linux thì máy bạn phải cài sẵn `proot` và gọi được từ PATH.
- Trên Android, chương trình Linux có giao diện sẽ mở thành cửa sổ Otter, cài xong là thấy trong danh sách app. **Chương trình có cửa sổ → Cài thư viện** trong Cài đặt → Linux cài những thứ mà đa số chương trình cần: GTK, icon, font, X server Xwayland cho các chương trình đời cũ, và PulseAudio để phát tiếng ra loa điện thoại. Cũng ở đó, **Micro cho chương trình Linux** cho phép chúng ghi âm.
- Chương trình nào cần gõ chữ sẽ tự báo và bàn phím ảo bật lên. Chương trình X11 không báo được, nên chạm vào không ra bàn phím: thay vào đó thanh tiêu đề của chúng có nút bàn phím.
- **Cài đặt → Linux → Thư mục của thiết bị trong Debian** có công tắc cho từng thư mục. Bật cái nào thì cái đó hiện trong `/root/Shared`, và chương trình trong Debian sửa, xóa được file ở đó. Bật Tải xuống thì trình duyệt trong Debian tải file về thẳng đó. Mặc định tắt hết, bạn bật mới có.
- Menu của file trong Tệp có mục **Mở bằng**, để mở file đó bằng một chương trình Linux, ví dụ LibreOffice cho văn bản.
- Kéo file từ Tệp thả vào Terminal là ra luôn đường dẫn, thả vào chương trình Linux thì chương trình mở hoặc đính kèm file đó. Thư mục chứa file phải được bật cho Debian.
- Thông báo của chương trình Linux hiện trong bảng thông báo của Otter. Script của bạn cũng gửi được bằng `notify-send` (`apt install libnotify-bin`).
- Link web và email trong chương trình Linux hay công cụ chạy trong Terminal sẽ mở bằng app của điện thoại. Nếu bạn cài trình duyệt trong Debian và đặt nó làm mặc định ở đó thì link mở bằng trình duyệt ấy.
- Nhạc và video đang phát trong chương trình Linux hiện phía trên các thông báo, có ảnh bìa và nút điều khiển. Firefox có sẵn, còn mpv thì cần `apt install mpv-mpris`. Phím phát và chuyển bài trên bàn phím cũng dùng được.

### 🪟 Chương trình Windows

Phần này mới làm, vẫn đang thử nghiệm. Cần điện thoại Android chip ARM 64-bit, trang nhớ (memory page) 4 KB, và bản build có engine PocketNT từ [third_party/pocketnt](third_party/pocketnt), trong đó có source và script build.

- **Cài đặt → Windows** tải những phần cần dùng của Windows 11 tiếng Anh từ server của Microsoft (4,5 GB), vừa tải vừa kiểm tra và giải nén. Lúc cài cần trống 6,9 GB, cài xong Windows chiếm khoảng 6,1 GB. Bạn phải tuân theo điều khoản của Microsoft.
- Trong lúc đó cứ để Otter mở. Bấm **Dừng** thì phần đã tải vẫn còn, bấm **Tiếp tục** là tải tiếp.
- Cài xong, chương trình Windows hiện trong danh sách app, mỗi cửa sổ của nó là một cửa sổ Otter. Windows chỉ chạy khi bạn mở chương trình đầu tiên, và tự tắt nửa phút sau khi đóng cái cuối cùng.
- Muốn cài chương trình thì nhấp đúp vào file `.exe` hoặc `.msi` trong Tệp. Với các file khác, **Mở bằng → Windows** sẽ mở bằng chương trình tương ứng trong Windows.
- Khi bạn đã cho Otter truy cập file, file trên điện thoại nằm ở ổ D trong Windows, thẻ nhớ thì ở ổ kế tiếp. Link web trong chương trình Windows mở bằng trình duyệt của điện thoại.
- Chương trình Windows nào thiếu file sẽ báo thiếu file gì. Nếu file đó thuộc bộ Visual C++ runtime của Microsoft, mà thường là vậy, Otter sẽ hỏi có cài luôn không, tải 26 MB.
- Chạm là click, nhấn giữ là chuột phải, vuốt là cuộn hoặc kéo thứ đang nằm dưới ngón tay. Chạm vào chỗ gõ chữ là bàn phím bật lên. Không thấy thì chọn **Bàn phím ảo** trong menu của cửa sổ.
- Copy trong Windows là dán được ngay bên Android. Ngược lại, copy bên Android rồi bấm Ctrl + V trong Windows cũng được.
- Chương trình Windows đọc và sửa được file riêng của Otter lẫn file ở ổ D, và dùng được mạng, nên chỉ chạy thứ bạn tin tưởng.

### 🤖 App Android

App trong điện thoại nằm sẵn trong danh sách app, mở ra trên màn hình điện thoại như với mọi launcher khác.

Chúng cũng mở được thành cửa sổ Otter, có thanh tiêu đề và có chỗ trên dock. Phần này mới làm, cần Android 13 trở lên.

- Android không cho app nào hiển thị app khác, nên phải nhờ một chương trình phụ nhỏ. Có hai cách chạy nó, đều nằm trong **Cài đặt → Ứng dụng Android**:
  - **Ngay trên điện thoại:** cài [Shizuku](https://shizuku.rikka.app), app chuyên cấp cho app khác những quyền mà chương trình phụ cần, rồi khởi động nó theo hướng dẫn trong app. Sau đó bấm **Dùng Shizuku** trong Otter. Từ đó Otter tự chạy chương trình phụ. Khởi động lại điện thoại thì phải bật lại Shizuku.
  - **Từ máy tính:** bật gỡ lỗi USB, cắm điện thoại vào máy tính rồi chạy lệnh ghi trong trang đó. Xong thì rút cáp ra được.
- Mũi tên trên thanh tiêu đề là nút Back, giống thao tác vuốt về của Android. Bấm chuột phải cũng vậy. **Chuyển sang màn hình điện thoại** trong menu **…** thì mở app toàn màn hình.
- Đóng cửa sổ là đóng app. Bàn phím ảo hiện ngay trong cửa sổ của app.
- **Chơi game cảm ứng bằng bàn phím và chuột:** chọn **Phím chơi game** trong menu **…**, bấm vào một nút trong game rồi nhấn phím muốn gán, hoặc dùng sẵn W A S D cho cần di chuyển. Với game bắn súng, nhấn phím bên trái số 1 để xoay góc nhìn bằng chuột, nút chuột để bắn, Esc để lấy lại chuột. F12 chuyển qua lại giữa chơi và gõ chữ. Cần Android 14 trở lên. Có game online không cho phép chơi kiểu này và có thể khóa tài khoản của bạn, nên xem luật của game trước.
- Chương trình phụ chỉ nghe lệnh từ Otter, và tự tắt khi Otter đóng hoặc điện thoại khởi động lại. App cấm chụp màn hình, như app ngân hàng, có thể chỉ hiện màu đen.

### 🖥️ Màn hình ngoài

Nếu điện thoại cho mở app trên màn hình khác (có desktop mode, hoặc bật **Force desktop mode** trong Tùy chọn nhà phát triển), cứ cắm màn hình vào là desktop của Otter tự chuyển sang đó, kèm mọi cửa sổ và chương trình đang mở. Điện thoại thành touchpad kèm bàn phím.

- Vuốt một ngón để di chuột, chạm để click. Chạm một cái, rồi chạm lại và vuốt để kéo. Hai ngón để cuộn. Chạm hai ngón hoặc nhấn giữ là chuột phải, chạm ba ngón là chuột giữa.
- Nút bàn phím để gõ chữ lên màn hình ngoài, gõ được cả vào chương trình Linux, Windows và app Android.
- Không chạm vào điện thoại một phút thì màn hình nó tối đen, đỡ tốn pin và đỡ bị lưu ảnh. Nó vẫn là touchpad: vuốt để di chuột, hoặc chạm để sáng lại.
- **Cài đặt → Màn hình ngoài** chỉnh tốc độ touchpad, cuộn tự nhiên, chạm để click và việc làm tối màn hình. Muốn Otter ở yên trên điện thoại thì tắt **Mở trên màn hình ngoài khi cắm vào**.
- Nếu điện thoại chỉ biết chiếu lại màn hình của nó, Otter sẽ báo cho bạn và ở lại trên điện thoại.
- Rút màn hình ra thì các cửa sổ quay về điện thoại và vẫn chạy tiếp. Otter nhớ vị trí cửa sổ trên từng màn hình.

Không có màn hình ngoài để thử? Bật một cái giả lập bằng `adb shell settings put global overlay_display_devices 1280x720/213`, tắt bằng `adb shell settings put global overlay_display_devices null`. Xem thêm [docs/monitor-verification.md](docs/monitor-verification.md).

### ⌨️ Cài đặt và phím tắt

- **Cài đặt → Phím tắt**: tìm theo tên lệnh hoặc theo phím, đặt phím tắt mới, hoặc bấm **Chọn phím tắt** nếu dùng cảm ứng. Phím bị trùng hoặc đã có chỗ khác dùng sẽ được báo trước khi áp dụng, và mỗi bộ phím tắt giữ thay đổi riêng.
- Mục nào đã đổi thì có vạch ở mép trái. Bấm vào vạch để trả riêng mục đó về mặc định, hoặc dùng **Đặt lại** ở cuối trang. Tìm `đã thay đổi` để xem tất cả những gì bạn đã chỉnh.
- Bấm cái chuông hoặc Ctrl + Shift + O để mở thông báo. Trên Android còn hiện cả pin, chỉnh được âm lượng máy, và có nút máy ảnh để chụp lại desktop.

| Thao tác | Phím tắt |
| --- | --- |
| Tìm app | Ctrl + Shift + L |
| Thông báo | Ctrl + Shift + O |
| Những gì đã copy trước đó (Android) | Ctrl + Alt + Space |
| Chụp màn hình (Android) | Ctrl + Shift + F5 |
| Cài đặt | Ctrl + , |
| Tìm trong Tệp hoặc Cài đặt | Ctrl + F |
| Cửa sổ tiếp theo hoặc trước đó | Ctrl + Shift + Y hoặc E |
| Đóng | Ctrl + Shift + K |
| Thu nhỏ, phóng to hoặc khôi phục | Ctrl + Shift + 2, 8 hoặc 5 |
| Nửa trái hoặc nửa phải màn hình | Ctrl + Shift + H hoặc M |
| Desktop trước hoặc sau | Ctrl + Shift + [ hoặc ] |
| Mang cửa sổ sang desktop trước hoặc sau | Ctrl + Alt + Shift + Page Up hoặc Page Down |

[Bảng phím tắt đầy đủ](packages/fluffy_desktop/docs/using.md) có thêm bộ phím Điều hướng và cách đưa cửa sổ vào góc. Phím tắt của hệ điều hành và trình duyệt có thể được ưu tiên hơn.

## 💻 Chạy trên máy nào

| Nền tảng | Chạy thế nào | Ghi chú |
|---|---|---|
| 🤖 **Android** | App toàn màn hình, cắm màn hình ngoài thì desktop chuyển sang đó | Tệp chỉ xin quyền truy cập mọi file khi bạn bấm **Cho phép truy cập**. |
| 🪟 **Windows** | App trong cửa sổ | Terminal dùng Command Prompt. Chưa có Linux. |
| 🐧 **Linux** | App trong cửa sổ | Cài đặt → Linux dùng được nếu máy đã cài `proot`. |
| 🌐 **Trình duyệt** | Web app | Tệp chỉ có file mẫu, không có Terminal. |

## 🔒 Quyền riêng tư

Otter chạy không cần mạng. Nó lên mạng khi bạn yêu cầu: tải Debian từ deb.debian.org, tải Windows từ Microsoft, và những gì bạn chạy trong Terminal hoặc trong Windows. Việc duy nhất nó tự làm là mỗi ngày một lần hỏi GitHub xem bản Otter mới nhất là bản nào, bắt đầu từ một ngày sau lần mở đầu tiên. GitHub thấy địa chỉ IP của bạn như mọi trang web khác, ngoài ra không biết gì về bạn. Tắt ở **Cài đặt → Cập nhật → Kiểm tra cập nhật**. Không tài khoản, không thu thập dữ liệu sử dụng, không gửi báo cáo lỗi.

Ghi chú, cài đặt, bố cục cửa sổ, thư mục đã ghim và kiểu xem đều nằm trên máy bạn. Trên Android, **Cài đặt → Sao lưu → Sao lưu ghi chú và cài đặt** cho phép Android chép chúng lên tài khoản Google của bạn, hoặc chuyển thẳng sang điện thoại mới. Mặc định đang tắt, còn Debian, Windows và các file khác thì không bao giờ được backup. Bố cục đã lưu không chứa nội dung ghi chú, ảnh xem trước hay mật khẩu. Lỡ không ghi được vào bộ nhớ, Otter vẫn giữ thay đổi cho tới khi bạn thoát, báo cho bạn biết và có nút **Thử lại**.

Trên Android, Tệp đưa file cho app khác qua một `FileProvider` riêng. File bạn xóa trên điện thoại nằm trong thư mục media của Otter, nên gỡ Otter là thùng rác đó cũng bị dọn sạch. Mức pin lấy từ broadcast của hệ thống, không cần xin quyền.

Otter không bao giờ dùng micro trừ khi bạn bật **Cài đặt → Linux → Micro cho chương trình Linux**, và lúc đó Android sẽ hỏi bạn. Otter chỉ mở micro khi có chương trình Linux đang ghi, hiện thông báo suốt lúc ấy, và chỉ chuyển âm thanh cho chương trình chứ không lưu lại gì.

## 🛠️ Build từ source

Cần Flutter 3.50.3 trở lên (Dart 3.14.3) và toolchain cho nền tảng bạn muốn build.

```bash
git clone --recurse-submodules https://github.com/SoFluffyOS/otter.git
cd otter
flutter pub get --enforce-lockfile
./scripts/check.sh --shared        # format, analyze và test Otter cùng Fluffy Desktop
cd apps/otter && flutter run -d <device>   # điện thoại Android, windows, linux hoặc chrome
```

Trên Windows thì dùng `./scripts/check.ps1 -Shared`. Lỡ clone mà quên submodule? Chạy `git submodule update --init --recursive`.

Script check cũng build được luôn:

```bash
./scripts/check.sh --shared --build-linux --build-web
./scripts/check.ps1 -Shared -BuildApk -BuildWeb -BuildWindows
```

| Bản build | Nằm ở đâu trong `apps/otter/build` |
| --- | --- |
| Android | `app/outputs/flutter-apk/app-debug.apk` |
| Windows x64 | `windows/x64/runner/Release/otter.exe` |
| Linux x64 | `linux/x64/release/bundle/otter` |
| Web | `web/`, phải mở qua HTTP |

[Test trên máy thật](apps/otter/integration_test/desktop_test.dart) chạy bằng Flutter engine thật: đứng ở `apps/otter` chạy `flutter test --no-pub -d windows integration_test/desktop_test.dart`, hoặc `-d linux`. [Test trên điện thoại](docs/verification.md#pixel-7) cài một bản test lên máy Android phụ. [Báo cáo kiểm tra](docs/verification.md) ghi rõ cái gì đã test và cái gì chưa.

### 🧭 Cấu trúc project

| Đường dẫn | Nội dung |
| --- | --- |
| [apps/otter](apps/otter) | Entry point, adapter cho tùy chọn và pin, lifecycle, tên và logo, thư mục của từng nền tảng |
| [modules/android_apps](modules/android_apps) | App của điện thoại trong cửa sổ Otter, qua chương trình phụ do Shizuku hoặc máy tính khởi động, và Cài đặt → Ứng dụng Android |
| [modules/desktop](modules/desktop) | View model của desktop, các app có sẵn (Ghi chú, Tệp, Cài đặt), bố cục, thông báo, hộp thoại giới thiệu |
| [modules/runtime](modules/runtime) | Terminal, công cụ của máy và Debian chạy bằng PRoot, phần cài Debian và Cài đặt → Linux |
| [modules/linux_apps](modules/linux_apps) | Chương trình Linux có giao diện: Wayland compositor của Otter, và window manager cho chương trình X11 chạy qua Xwayland |
| [modules/updates](modules/updates) | Báo khi có bản Otter mới, tải về và kiểm tra bản đó, cùng Cài đặt → Cập nhật |
| [modules/windows_apps](modules/windows_apps) | Chương trình Windows có giao diện: phần nối với engine PocketNT, phần cài Windows và Cài đặt → Windows |
| [modules/monitor](modules/monitor) | Desktop trên màn hình ngoài, touchpad, gửi thao tác sang màn hình ngoài và Cài đặt → Màn hình ngoài |
| [packages/otter_display](packages/otter_display) | Plugin Android: tìm màn hình, mở Otter trên đó và truyền tin giữa hai màn hình |
| [packages/otter_install](packages/otter_install) | Phần dùng chung của các trình cài: tải tiếp chỗ đang dở, hủy, dung lượng trống, và bảng cài đặt trong Cài đặt |
| [packages/otter_pictures](packages/otter_pictures) | Hiện hình ảnh của chương trình trên Android mà không phải copy qua Dart |
| [packages/otter_programs](packages/otter_programs) | Phần dùng chung cho chương trình của hệ điều hành khác: cửa sổ chờ lúc chương trình đang mở, và gõ chữ bằng bàn phím điện thoại |
| [packages/fluffy_desktop](packages/fluffy_desktop) | Desktop shell (submodule): cửa sổ, dock, danh sách app, Cài đặt, Tệp và design system |
| [packages/wayland_server](packages/wayland_server) | Giao thức Wayland viết hoàn toàn bằng Dart (submodule) |
| [third_party/proot](third_party/proot) | Source của PRoot và talloc, script build và các bản build đi kèm app Android |
| [third_party/virglrenderer](third_party/virglrenderer) | virglrenderer, phần vẽ 3D bằng chip đồ họa cho chương trình Linux: source, các thay đổi, script build và các bản build đi kèm app Android |
| [third_party/pocketnt](third_party/pocketnt) | Engine PocketNT cho chương trình Windows: source, script build và các bản build đi kèm app Android |

Dependency chỉ đi một chiều: apps, rồi modules, rồi packages. Quy ước code và quy tắc thiết kế nằm trong [AGENTS.md](AGENTS.md).

### 🔗 Cập nhật Fluffy Desktop

Commit bên Fluffy Desktop trước, rồi trỏ Otter sang commit đó và check cả hai:

```bash
git -C packages/fluffy_desktop fetch origin
git -C packages/fluffy_desktop switch --detach <commit>
git -C packages/fluffy_desktop submodule update --init --recursive
./scripts/check.sh --shared
git add packages/fluffy_desktop
```

## 🤝 Đóng góp

Gặp bug hay có ý tưởng thì [mở issue](https://github.com/SoFluffyOS/otter/issues/new/choose) nhé. Việc cần làm cũng nằm hết trong [issues](https://github.com/SoFluffyOS/otter/issues), cái nào đang làm thì có label **wip**. Muốn góp code thì đọc [CONTRIBUTING.md](CONTRIBUTING.md) trước.

Tìm ra lỗ hổng bảo mật? Báo riêng cho mình nhé: xem [SECURITY.md](SECURITY.md).

## ❤️ Sponsor

Otter miễn phí. Nếu bạn thích dự án này thì có thể [sponsor mình trên GitHub](https://github.com/sponsors/simonpham) ❤️

## 📜 License

Otter dùng [GPL-3.0](LICENSE). Font, icon, PRoot, PocketNT và các package đi kèm giữ license riêng của chúng, xem trong app ở **Giới thiệu Otter → Giấy phép**.

## Happy Coding 🦦
