<p align="center">
  <img src="apps/otter/assets/otter.png" alt="Otter" width="128" height="128">
</p>

<h1 align="center">Otter: Pocket Desktop</h1>

<p align="center">
  <b>装进口袋的桌面。窗口、文件，还有真正的 Linux，都在手机上，离线可用。</b>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="许可证：GPL-3.0"></a>
  <a href="https://github.com/sponsors/simonpham"><img src="https://img.shields.io/badge/sponsor-%E2%9D%A4-db61a2" alt="赞助"></a>
</p>

<p align="center">
  <a href="README.md">English</a> | <a href="README.vi.md">Tiếng Việt</a> | 简体中文
</p>

<p align="center">
  <a href="https://github.com/SoFluffyOS/otter/issues/1"><img src="https://github.com/user-attachments/assets/79ac1ca0-7e4c-42b3-89b1-bc61f822d53b" alt="Pixel 7 上的 Otter 桌面：Linux 的 Lumide 和 GIMP，Windows 的画图和命令提示符，还有 Android 自己的设置，各占一个窗口" width="100%"></a>
</p>

大家好 👋

现在的手机，性能已经赶上几年前的笔记本，却还是一次只能用一个应用。接上显示器，多数手机也只是把手机画面放大。

**Otter** 把 Android 手机变成一台桌面电脑：可以重叠的窗口、Dock、文件管理器、终端和 Debian Linux，既能在手机屏幕上用，也能在外接显示器上用。同一个应用还能在 Windows 和 Linux 上以窗口运行，或者在浏览器里打开。

- 🪟 **真正的桌面。** 窗口可以拖动、贴边分屏、调整大小，有 Dock、启动器、通知和快捷键。
- 🐧 **自带 Linux。** 一分钟左右装好 Debian，需要什么就 `apt install`。不用 root。
- 🙅 **离线可用，没有账号，不收集数据。** Otter 只在两种情况下联网：你要下载 Debian 或 Windows 时，以及每天检查一次有没有新版本。检查更新可以关掉。

> 🧪 **现状：第一个测试版。** 还有不少小问题，尤其是 Windows 程序和 Android 应用这两部分。目前在 Pixel 7 上测试过。

📸 **[看截图](https://github.com/SoFluffyOS/otter/issues/1)** · 🔨 **[正在做什么](https://github.com/SoFluffyOS/otter/issues?q=is%3Aissue+is%3Aopen+label%3Awip)** · 🗺️ **[接下来做什么](https://github.com/SoFluffyOS/otter/issues)**

其他文档目前只有英文。Otter 的界面目前有英文和越南语，还没有中文，所以下面的菜单名保留英文。

## 📦 安装

到 **[Releases](https://github.com/SoFluffyOS/otter/releases)** 下载最新版本。

- **Android** 7 或更高版本，64 位 ARM 手机：在手机上打开 `Otter-android.apk`，系统询问时，允许浏览器或文件管理器安装应用。
- **Windows**：解压后运行 `otter.exe`。程序没有签名，Windows 可能会先弹出警告。
- **Linux**：解压 tar 包后运行 `otter`。

校验值在一起发布的 `SHA256SUMS` 里。

Otter 每天检查一次有没有新版本，有的话会在通知里告诉你。更新内容在 **Settings → Updates** 里看。在 Android 上可以直接安装，覆盖旧版本，笔记、文件和设置都会保留。在 Windows 和 Linux 上会带你去下载页面。

## ✨ 能做什么

### 🪟 桌面

- 拖标题栏移动窗口。拖到屏幕边缘自动分屏，双击标题栏最大化，也可以用 **…** 菜单。两个窗口并排时，拖中间的分界线，两边一起变大变小。屏幕够宽的话，拖到底边可以三个窗口并排。
- 窗口是毛玻璃上的圆角卡片，内外圆角像 Mac 一样对得上。圆角大小和间距可以在 **Settings → Appearance** 里调，毛玻璃和卡片效果也可以关掉。
- 打开的应用在 Dock 图标下面有一个小圆点。拖动 **Open app mark** 滑块，当前应用的圆点会变成一条短横。
- 点 Dock 上的当前应用可以最小化，再点一次恢复。在壁纸、标题栏或 Dock 上右键或长按，有更多选项。
- Dock 可以隐藏，用屏幕底部的小横条再叫出来。
- 一件事一个桌面：在壁纸菜单里选 **New desktop**，或者在窗口的 **…** 菜单里选 **Move to a new desktop**。有两个以上桌面时，点 Dock 上的数字可以切换、新建或关闭当前桌面。
- 想让视频或计算器一直显示在前面：在它的 **…** 菜单里选 **Keep on top**。
- 弹出屏幕键盘时，浮动窗口会缩小并保持间距，不会被键盘挡住。
- 用照片当壁纸：**Settings → Appearance → Picture**，或者在 Files 里打开图片，选 **Set as wallpaper**。**Fill** 会裁剪铺满屏幕，**Fit** 显示整张图。
- 想让显示器用另一张壁纸？打开 **Settings → Monitor → Different wallpaper on the monitor**，然后在显示器上选。
- **Settings → Dock & windows → Save layout** 会记住打开的应用和窗口位置。打开 **Open saved layout at startup**，下次启动自动恢复。

### 📁 Files（文件）

- 点 **Allow access**，再给 Otter 打开“所有文件访问权限”，就能浏览手机存储和存储卡。在 Windows 和 Linux 上，可以浏览用户主目录、其中的常用文件夹和所有磁盘。
- 支持标签页、复制、移动、重命名，还有可以撤销的回收站。
- **Ctrl + F** 会搜索当前文件夹和里面的子文件夹。
- 双击 ZIP、7z、`.tar.gz` 或 `.tar.xz` 文件就会解压到旁边。选中文件后，在菜单里选 **Compress to ZIP file** 就能打包成 ZIP。
- 支持预览。文本和代码文件用 Notes 打开，改动直接保存到原文件。其他文件交给系统选择的应用打开。
- 选中文件后，在菜单里选 **Share…** 可以发给其他 Android 应用；选 **Open with → Android app…** 可以用它们打开。
- 在浏览器里，Files 只有一些只读的示例文件。

### 📝 Notes（笔记）

- 笔记的第一行就是标题。点加号新建一条。
- 撤销、重做和字号都作用于当前这条笔记。
- 边写边存。下次打开 Notes，会回到上次那条，其他笔记在两页纸图标的按钮里。
- 每条笔记是一个文本文件，以第一行命名：手机上在 **Files → Otter → Notes**，Windows 和 Linux 上在“文档”里的 **Otter Notes** 文件夹。在 Files 里打开它，会直接进入 Notes。
- 在手机上，卸载 Otter 会把笔记一起删掉，想留的请先复制到手机存储。也可以打开 **Settings → Backup**，让 Android 帮你备份。
- 在浏览器里，笔记只保存在内存里，关掉就没了。

### 💻 终端和 Linux

- **Terminal** 打开设备自带的 shell：手机上是带 toybox 的 Android shell，Linux 上是你自己的 shell，Windows 上是命令提示符。
- `vim`、`top` 这类占满窗口的程序都能用，颜色和交互输入也正常。shell 退出后，点 **Start again** 可以在同一个窗口里重新开一个。
- 触屏上，终端下方有一排屏幕键盘没有的按键：Esc、Tab、Ctrl 和方向键。最后一个键是粘贴，选中文字时变成复制。先点 Ctrl 再点其他键，就是组合键。打开 **ấ** 键，键盘就能把几次按键合成一个字母，比如越南语的 Telex 输入法。用鼠标时，右键复制和粘贴。
- 关闭窗口，里面运行的程序也会结束。
- **Settings → Linux** 可以给终端安装 Debian 13。**Check download size** 会显示需要多少空间：下载约 31 MB，装好后占 145 MB。**Install Debian** 从 deb.debian.org 下载 Debian 官方软件包，逐个校验后安装，有进度显示，也可以随时 **Cancel**。最后还会装上之后发布的安全更新，多下载几 MB。以后点那里的 **Update Debian** 就能更新，你装的程序也会一起更新。在 Pixel 7 上大约一分钟。
- 之后新开的终端就在 Debian 里，以 root 身份运行，起始目录是 `/root`，用 `apt` 安装更多软件。**Terminal uses** 可以让新终端改回设备自带的工具，**Remove Debian** 会删除 Debian 里的所有内容。
- 打开 **Settings → Linux → 3D on the graphics chip** 后，Linux 程序会用手机自己的图形芯片绘制，支持 OpenGL 3.3。默认关闭，因为目前只在 Pixel 7 上试过。
- Chromium 以及基于它的聊天软件和代码编辑器，开着沙盒时拒绝以 root 身份运行，而这里的 Debian 里一切都是 root。打开 **Settings → Linux → Chromium without its sandbox** 后就能启动。默认关闭，因为关掉沙盒后，恶意网页就能碰到 Otter 能访问的一切。Firefox 不需要这个开关。
- 进程超过 32 个时，Android 会关掉一部分程序，而光一个浏览器就可能占十个。快到上限时 Otter 会提醒你，**Settings → Linux → Android's limit on programs** 里说明了怎么关闭这个限制。
- Android 版自带 [third_party/proot](third_party/proot) 里的 PRoot，源码和构建脚本也在那里。在 Linux 上，需要系统里已经有 `proot` 命令。
- 在 Android 上，Linux 图形程序会显示为 Otter 窗口，装好后就出现在启动器里。Settings → Linux 里的 **Programs with windows → Install libraries** 会装上多数程序需要的东西：GTK、图标、一款字体、给老程序用的 X 服务器 Xwayland，以及让声音从手机播放的 PulseAudio。同一页的 **Microphone for Linux programs** 可以让它们录音。
- 程序需要输入文字时会通知 Otter，屏幕键盘随之弹出。X11 程序没法通知，点了也不会弹出键盘，所以它们的标题栏上有一个键盘按钮。
- **Settings → Linux → This device's folders in Debian** 里，每个文件夹有一个开关。打开的文件夹会出现在 `/root/Shared`，Debian 里的程序就可以修改和删除里面的文件。打开 Downloads 后，Debian 里的浏览器会把文件下载到那里。默认全部关闭。
- 在 Files 里，文件的菜单有 **Open with**，可以用 Linux 程序打开它，比如用 LibreOffice 打开文档。
- 把 Files 里的文件拖到终端，会直接输入它的路径；拖到 Linux 程序上，程序会打开或附加这个文件。文件所在的文件夹要先对 Debian 打开。
- Linux 程序的通知会显示在 Otter 的通知面板里。你自己的脚本也可以用 `notify-send` 发通知（`apt install libnotify-bin`）。
- Linux 程序和终端工具里的网页、邮件链接会用手机上的应用打开。如果你在 Debian 里装了浏览器，并在那里设为默认，就用那个浏览器打开。
- Linux 程序正在播放的音乐和视频会显示在通知上方，带封面和控制按钮。Firefox 直接支持，mpv 需要 `apt install mpv-mpris`。键盘上的播放键和切歌键也能用。

### 🪟 Windows 程序

这部分刚做出来，还在试验。需要 64 位 ARM 处理器、内存页大小为 4 KB 的 Android 手机，以及带 PocketNT 引擎的构建。引擎的源码和构建脚本在 [third_party/pocketnt](third_party/pocketnt)。

- **Settings → Windows** 从微软自己的服务器只下载英文版 Windows 11 中用得到的部分（4.5 GB），边下载边校验、解压。安装时需要 6.9 GB 可用空间，装好后 Windows 约占 6.1 GB。使用时须遵守微软的许可条款。
- 安装过程中请让 Otter 保持打开。点 **Stop** 会保留已下载的部分，点 **Continue** 接着下载。
- 装好后，Windows 程序会出现在启动器里，每个窗口都是一个 Otter 窗口。打开第一个程序时 Windows 才启动，最后一个关闭半分钟后自动停止。
- 要安装程序，在 Files 里双击它的 `.exe` 或 `.msi` 文件。其他文件可以用 **Open with → Windows**，交给 Windows 里对应的程序打开。
- 允许 Otter 访问文件后，手机里的文件在 Windows 中是 D 盘，存储卡是后面的盘。Windows 程序里的网页链接会用手机浏览器打开。
- 如果 Windows 程序缺少文件，会提示缺的是哪一个。如果它属于微软的 Visual C++ 运行库（多数情况都是），Otter 会问你要不要安装，下载 26 MB。
- 轻点是单击，长按是右键，滑动是滚动，或者拖动手指下的东西。点到输入文字的地方，键盘会自动弹出。没弹出的话，在窗口菜单里选 **On-screen keyboard**。
- 在 Windows 里复制的内容会马上进入手机剪贴板。在 Windows 里按 Ctrl + V，可以粘贴手机剪贴板的内容。
- Windows 程序能读取和修改 Otter 自己的文件和 D 盘里的文件，也能联网，所以只运行你信得过的程序。

### 🤖 Android 应用

手机里的应用都在启动器里，点开后在手机屏幕上打开，和其他桌面启动器一样。

它们也可以显示为 Otter 窗口，有标题栏，也会出现在 Dock 上。这部分刚做出来，需要 Android 13 或更高版本。

- Android 不允许一个应用显示另一个应用，所以需要一个小的辅助程序。启动它有两种办法，都在 **Settings → Android apps** 里：
  - **只用手机：** 安装 [Shizuku](https://shizuku.rikka.app)，它能把辅助程序需要的权限授权给其他应用，按它自己的步骤启动，再在 Otter 里点 **Use Shizuku**。以后 Otter 会自己启动辅助程序。手机重启后，需要重新启动 Shizuku。
  - **用电脑：** 打开 USB 调试，用数据线连上电脑，在电脑上运行页面里的命令。之后就可以拔线了。
- 标题栏上的箭头是返回，和 Android 的返回手势一样，右键也是返回。想全屏打开，用 **…** 菜单里的 **Move to the phone's screen**。
- 关闭窗口就是关闭应用。屏幕键盘在应用自己的窗口里弹出。
- **用键盘和鼠标玩触屏游戏：** 在 **…** 菜单里选 **Game controls**，点一下游戏里的按钮，再按要绑定的键，也可以直接用 W A S D 控制摇杆。玩射击游戏时，按数字 1 左边的键用鼠标转动视角，鼠标键开火，按 Esc 释放鼠标。F12 在玩游戏和打字之间切换。需要 Android 14 或更高版本。有些网游不允许这样玩，可能会封号，请先看清游戏规则。
- 辅助程序只接受 Otter 的指令，Otter 关闭或手机重启后就会结束。禁止截屏的应用，比如银行类应用，可能显示为黑屏。

### 🖥️ 外接显示器

如果手机支持在其他屏幕上打开应用（有桌面模式，或者开发者选项里有 **Force desktop mode**），插上显示器，Otter 的桌面会自动移过去，打开的窗口和程序也一起过去。手机就变成带键盘的触控板。

- 单指滑动移动指针，轻点是单击。轻点一下，再按住滑动，就是拖动。双指滚动。双指轻点或长按是右键，三指轻点是中键。
- 点键盘按钮，可以在显示器上输入文字，Linux、Windows 程序和 Android 应用里也能输入。
- 一分钟没碰手机，手机屏幕就会变黑，省电也防烧屏。它仍然是触控板：滑动就能移动指针，点一下屏幕会重新亮起。
- **Settings → Monitor** 可以调节触控板速度、自然滚动、轻点单击和自动变黑。想让 Otter 留在手机上，关掉 **Open on an attached monitor**。
- 如果手机只能镜像屏幕，Otter 会提示你，并留在手机上。
- 拔掉显示器，窗口会回到手机上，程序继续运行。每个屏幕上窗口的位置，Otter 都会记住。

手边没有显示器？用 `adb shell settings put global overlay_display_devices 1280x720/213` 可以打开一个模拟显示器，用 `adb shell settings put global overlay_display_devices null` 关闭。详见 [docs/monitor-verification.md](docs/monitor-verification.md)。

### ⌨️ 设置和快捷键

- **Settings → Shortcuts**：按命令名或按键搜索，录制新的快捷键，触屏上可以用 **Choose shortcut**。有冲突或被占用的按键，应用之前就会提示。每套方案各自保存改动。
- 改过的设置，左边缘有一个标记。点它可以单独恢复这一项，也可以用页面底部的 **Reset**。搜索 `modified` 会列出你改过的所有设置。
- 点铃铛或按 Ctrl + Shift + O 打开通知。在 Android 上还会显示电量，也能调节手机音量，点相机图标可以给桌面截屏。

| 操作 | 快捷键 |
| --- | --- |
| 搜索应用 | Ctrl + Shift + L |
| 通知 | Ctrl + Shift + O |
| 之前复制过的内容（Android） | Ctrl + Alt + Space |
| 截屏（Android） | Ctrl + Shift + F5 |
| 设置 | Ctrl + , |
| 在 Files 或 Settings 里搜索 | Ctrl + F |
| 下一个或上一个窗口 | Ctrl + Shift + Y 或 E |
| 关闭 | Ctrl + Shift + K |
| 最小化、最大化或还原 | Ctrl + Shift + 2、8 或 5 |
| 左半屏或右半屏 | Ctrl + Shift + H 或 M |
| 上一个或下一个桌面 | Ctrl + Shift + [ 或 ] |
| 把窗口移到上一个或下一个桌面 | Ctrl + Alt + Shift + Page Up 或 Page Down |

[完整的快捷键列表](packages/fluffy_desktop/docs/using.md)里还有 Navigation 方案和贴到四角的按键。系统和浏览器自己的快捷键可能会优先。

## 💻 支持的平台

| 平台 | 运行方式 | 说明 |
|---|---|---|
| 🤖 **Android** | 全屏应用，接上显示器后桌面会移过去 | 只有点了 **Allow access**，Files 才会申请“所有文件访问权限”。 |
| 🪟 **Windows** | 窗口应用 | 终端用的是命令提示符。还不支持 Linux。 |
| 🐧 **Linux** | 窗口应用 | 装了 `proot` 就能用 Settings → Linux。 |
| 🌐 **浏览器** | 网页应用 | Files 只有示例文件，没有终端。 |

## 🔒 隐私

Otter 可以离线使用，在你要求时才联网：从 deb.debian.org 下载 Debian，从微软下载 Windows，以及你在终端或 Windows 里运行的程序。它自己只做一件事：从第一次打开的第二天起，每天向 GitHub 查询一次 Otter 的最新版本。GitHub 和其他网站一样能看到你的 IP 地址，除此之外对你一无所知。可以在 **Settings → Updates → Check for updates** 里关掉。没有账号，没有数据统计，也不上传崩溃报告。

笔记、设置、窗口布局、固定的文件夹和视图设置都保存在设备上。在 Android 上，打开 **Settings → Backup → Back up notes and settings**，Android 就可以把它们备份到你的 Google 账号，或者直接传到新手机。这个选项默认关闭，Debian、Windows 和你的其他文件永远不会备份。保存的布局里不会有笔记内容、预览或密码。如果写入存储失败，Otter 会在这次运行期间保留你的改动，给出提示，并提供 **Try again**。

在 Android 上，Files 通过私有的 `FileProvider` 把文件交给其他应用。手机上删除的文件放在 Otter 的媒体文件夹里，所以卸载 Otter 会清空这个回收站。电量来自系统广播，不需要任何权限。

除非你打开 **Settings → Linux → Microphone for Linux programs**，否则 Otter 不会使用麦克风，打开时 Android 会先问你。只有在 Linux 程序录音时 Otter 才会开启麦克风，期间一直显示通知，声音只交给程序，Otter 不保存任何内容。

## 🛠️ 从源码构建

需要 Flutter 3.50.3 或更高版本（Dart 3.14.3），以及目标平台的工具链。

```bash
git clone --recurse-submodules https://github.com/SoFluffyOS/otter.git
cd otter
flutter pub get --enforce-lockfile
./scripts/check.sh --shared        # 格式化、静态分析并测试 Otter 和 Fluffy Desktop
cd apps/otter && flutter run -d <device>   # Android 手机、windows、linux 或 chrome
```

在 Windows 上用 `./scripts/check.ps1 -Shared`。克隆时漏了子模块？运行 `git submodule update --init --recursive`。

检查脚本也可以顺便构建：

```bash
./scripts/check.sh --shared --build-linux --build-web
./scripts/check.ps1 -Shared -BuildApk -BuildWeb -BuildWindows
```

| 构建 | 在 `apps/otter/build` 下的位置 |
| --- | --- |
| Android | `app/outputs/flutter-apk/app-debug.apk` |
| Windows x64 | `windows/x64/runner/Release/otter.exe` |
| Linux x64 | `linux/x64/release/bundle/otter` |
| Web | `web/`，需要通过 HTTP 访问 |

[真机测试](apps/otter/integration_test/desktop_test.dart)跑在真正的 Flutter 引擎上：在 `apps/otter` 里运行 `flutter test --no-pub -d windows integration_test/desktop_test.dart`，或者用 `-d linux`。[手机测试](docs/verification.md#pixel-7)会在备用 Android 设备上安装一个测试版。[验证报告](docs/verification.md)列出了哪些已经测过，哪些还没有。

### 🧭 项目结构

| 路径 | 内容 |
| --- | --- |
| [apps/otter](apps/otter) | 入口、偏好设置和电量的适配、生命周期、名称和图标、各平台目录 |
| [modules/android_apps](modules/android_apps) | 把手机应用显示为 Otter 窗口（通过由 Shizuku 或电脑启动的辅助程序），以及 Settings → Android apps |
| [modules/desktop](modules/desktop) | 桌面的 view model、自带应用（Notes、Files、Settings）、布局、通知、“关于”窗口 |
| [modules/runtime](modules/runtime) | 终端、设备自带的工具、PRoot 下的 Debian、Debian 安装程序和 Settings → Linux |
| [modules/linux_apps](modules/linux_apps) | Linux 图形程序：Otter 的 Wayland 合成器，以及给 Xwayland 下的 X11 程序用的窗口管理器 |
| [modules/updates](modules/updates) | 有新版本时通知你，下载并校验新版本，以及 Settings → Updates |
| [modules/windows_apps](modules/windows_apps) | Windows 图形程序：和 PocketNT 引擎的连接、Windows 安装程序和 Settings → Windows |
| [modules/monitor](modules/monitor) | 外接显示器上的桌面、触控板、向显示器发送输入，以及 Settings → Monitor |
| [packages/otter_display](packages/otter_display) | Android 插件：查找显示器，在上面打开 Otter，并在两块屏幕之间传递消息 |
| [packages/otter_install](packages/otter_install) | 各安装程序共用的部分：断点续传、取消、可用空间检查，以及设置里的安装面板 |
| [packages/otter_pictures](packages/otter_pictures) | 在 Android 上直接显示程序画面，不经过 Dart 复制 |
| [packages/otter_programs](packages/otter_programs) | 其他系统的程序共用的部分：等待程序启动的窗口，以及用手机键盘输入 |
| [packages/fluffy_desktop](packages/fluffy_desktop) | 桌面外壳（子模块）：窗口、Dock、启动器、Settings、Files 和设计系统 |
| [packages/wayland_server](packages/wayland_server) | 纯 Dart 实现的 Wayland 协议（子模块） |
| [third_party/proot](third_party/proot) | PRoot 和 talloc 的源码、构建脚本，以及 Android 版附带的构建产物 |
| [third_party/virglrenderer](third_party/virglrenderer) | virglrenderer，让 Linux 程序用图形芯片绘制 3D：源码、改动、构建脚本，以及 Android 版附带的构建产物 |
| [third_party/pocketnt](third_party/pocketnt) | 运行 Windows 程序的 PocketNT 引擎：源码、构建脚本，以及 Android 版附带的构建产物 |

依赖只有一个方向：apps 依赖 modules，modules 依赖 packages。代码约定和设计规则见 [AGENTS.md](AGENTS.md)。

### 🔗 更新 Fluffy Desktop

先在 Fluffy Desktop 里提交改动，再让 Otter 指向那个提交，然后两边一起检查：

```bash
git -C packages/fluffy_desktop fetch origin
git -C packages/fluffy_desktop switch --detach <commit>
git -C packages/fluffy_desktop submodule update --init --recursive
./scripts/check.sh --shared
git add packages/fluffy_desktop
```

## 🤝 参与贡献

遇到 bug 或者有想法，欢迎[提 issue](https://github.com/SoFluffyOS/otter/issues/new/choose)。待办事项也都在 [issues](https://github.com/SoFluffyOS/otter/issues) 里，正在做的带有 **wip** 标签。想贡献代码，先看 [CONTRIBUTING.md](CONTRIBUTING.md)。

发现安全问题？请私下报告，方式见 [SECURITY.md](SECURITY.md)。

## ❤️ 赞助

Otter 是免费的。如果你喜欢这个项目，可以[在 GitHub 上赞助我](https://github.com/sponsors/simonpham) ❤️

## 📜 许可证

Otter 使用 [GPL-3.0](LICENSE) 许可证。附带的字体、图标、PRoot、PocketNT 和各个软件包保留各自的许可证，可以在应用的 **About Otter → Licenses** 里查看。

## Happy Coding 🦦
