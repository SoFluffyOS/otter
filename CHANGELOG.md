# Changelog

What changes for you in each version of Otter. The newest is on top.

## [Unreleased]

## [0.4.0] - 2027-01-02

Play touch games with a keyboard and mouse, draw with your pen's pressure in Krita, and open files with Linux and Windows programs straight from Files. Linux programs now fit in with the rest of the desktop: their notifications, music, links, colors and dialogs. And what you leave running goes on while you are in another app.

### Added

- **Play touch games with a keyboard and mouse**: **Game controls** in the **…** menu of an Android app's window puts keys on the game's own buttons and its stick. Click a button in the game and press the key for it, or start with W A S D. In a shooter, the key left of 1 takes the mouse to look around, its buttons fire, and Esc gives it back. F12 switches between playing and typing, and you can mark the button that opens a game's chat, so that its key lets you type until Enter. Each game keeps its own controls, and you can save them as a file for someone else, or open theirs. It needs Android 14 or later. Some online games don't allow this and can block your account for it, so check the game's rules first.
- **Commands and programs go on while you are in another app**: Android froze them about a minute after you left Otter, so a long `apt upgrade` stood still and an SSH connection dropped. A notification shows while they run, and its **Keep awake** keeps them going with the screen off too.
- **Draw with a pen in Linux programs**: Krita, Inkscape and others get your pen's pressure and tilt, where it hovers, and its eraser end. In other programs the pen points like a mouse: it selects text, and a finger scrolls.
- **Open a file with a Linux program**: **Open with** in the menu of a file in Files lists the programs in Debian for it, such as LibreOffice for a letter. A file that no app on your phone opens goes to one of them when you double-click it.
- **Open Windows programs and installers from Files**: double-click an `.exe` or `.msi` file you downloaded. **Open with → Windows** hands any other file to the program Windows has for it.
- **Paste something you copied before**: Ctrl + Alt + Space lists the last 25 texts, from Otter, Linux, Windows and Android programs. Choose one and it is pasted where you were typing. The list is only in memory, so it is gone when Otter closes, and **Clear history** empties it sooner. **Remove a text** takes out just one. Passwords that an Android app or a Linux password manager marks as such stay out of it. One copied in a Windows program doesn't yet. You can change the shortcut in **Settings → Shortcuts**.
- **Notifications from Linux programs** show in Otter's notification panel, with their buttons and progress. Choosing one brings its program forward, and a chat program that allows it gets your answer from right there.
- **Drag files from Files onto a Terminal or a Linux program**: the Terminal types their paths, and a program opens or attaches them as from any file manager. Files in a folder that Debian doesn't have say so, and where to turn it on.
- **See what is in a file without opening it**: Files shows a frame of each video, the covers of songs, the first page of PDFs, the icons of `.apk` files, and photos in HEIC. **Preview** shows them larger.
- **Unpack archives and make ZIP files in Files**: double-click a ZIP file, or choose **Extract** in its menu, and what is in it appears beside it. **Compress to ZIP file** packs the files and folders you selected. Both show how far they are, and can be stopped and undone. 7z files open the same way, and so do `.tar.gz`, `.tar.xz` and others made for Linux. ZIP and 7z files with a password ask for it.
- **Search looks in the folders inside too**: Ctrl + F in Files found only what was in the open folder. Each find shows where it is, **Open its folder** in its menu goes there, and Back returns to the results.
- **Edit text files where they are**: a text or code file opens in Notes from Files, and what you change goes into the file itself. It keeps its name, and code shows in a fixed-width font. **Open with → Notes** tries files without a known ending too.
- **Notes shows what other programs change in a file**: edit a file in the Terminal while it is open in Notes, and the new text shows at once. What you typed and isn't saved yet is never replaced: it goes into a file beside it.
- **Find and replace text in Notes**: Ctrl + F, or the magnifier in the toolbar, goes from one match to the next and says how many there are. Ctrl + H puts other words in their place, one by one or all at once.
- **See how much a folder takes**: **Properties** in its menu, or Alt + Enter, counts what is inside. It also tells the type, place and date of any file, and the size of several items together.
- **Share files from Files**: **Share…** in the menu of the files you selected sends them to a chat, an email or any other Android app. **Open with → Android app…** opens any file in one, also text, which Otter opens itself, and ZIP files.
- **Your phone's files in Windows programs**: they are on drive D, with memory cards after it, once Otter may use your files.
- **Linux programs know your shared folders**: once you turn on Downloads under **Settings → Linux → This device's folders in Debian**, Firefox saves there, where your Android apps find it. File windows list the folders for pictures, music, videos and documents by name.
- **Linux programs are light or dark with Otter**: LibreOffice, Firefox, Chromium and others follow as you switch, and older ones and VLC from their next start. The white buttons of LibreOffice can be seen now.
- **Linux programs use your accent color**: choose one in **Settings → Appearance**, and Firefox and GNOME's newer programs change at once. Those built with Qt, such as VLC and Kate, have it from their next start. GNOME's programs take the closest of their own colors, and older ones such as LibreOffice and GIMP stay blue.
- **Links in Windows programs open in the phone's browser**: they did nothing before.
- **Links in Linux programs open in the phone's browser**, and so do the pages tools in the Terminal open to sign you in. If you install a browser in Debian and make it the default there, it gets them.
- **Control what Linux programs play**: music and videos in Firefox, mpv and other players show over the notifications with their cover, play, next and how far they are. The desktop's **Media controls** widget shows them too, and a keyboard's play and next keys work.
- **Change the phone's volume from the desktop**: a slider over the notifications, with a speaker that mutes. The dock shows when the sound is off.
- **Choose where sound plays**: with a monitor or headphones, a button beside the volume opens Android's list of them, on Android 14 and newer. At a monitor, the list shows on the phone.
- **A wallpaper of its own on the monitor**: turn on **Settings → Monitor → Different wallpaper on the monitor**, and what you choose there leaves the phone's alone.
- **Update Debian from Settings**: **Settings → Linux → Update Debian** gets the security fixes and newer versions of Debian and the programs in it.
- **Size windows that sit side by side**: drag the line between them and both change, corners too. The sizes come back with the windows.
- **Three windows in a row on a wide screen**: drag a window to the bottom edge, choose a third under **Snap** in its **…** menu, or press Ctrl + Shift + 4, 0 or 6.
- **Take a screenshot of the desktop**: the camera over the notifications, or Ctrl + Shift + F5, saves one in Pictures → Screenshots. At a monitor, the phone's own buttons only take one of the touchpad.
- **Keep a window on top**: choose **Keep on top** in its **…** menu, and a video or a calculator stays in front while you work in another window.
- **A video popped out of Firefox or Chromium stays in front**, small and in the corner. Windows of older Linux programs that ask to stay on top do too, as with **Always on top** in VLC.
- **The screen stays on during a video in a Linux program**, as long as its window shows.
- **Linux programs come forward when they should**: open a file or a link from one program in another that is already open, or press a button on its notification, and its window comes to the front. Only the program you are in can ask for that, so nothing comes up over what you type.
- **Otter warns you before Android closes your Linux programs**: Android allows 32 extra processes, and a browser alone can take ten. **Settings → Linux → Android's limit on programs** shows how to turn that off. When Android does close one, Otter says so, and nothing of it keeps running unseen and using the battery.
- **Look around with the mouse in Linux games**: the view no longer stops when the pointer reaches the window's edge. The game's menu gives the pointer back, and so does leaving its window by the keyboard.
- **Chromium, and programs built on it, can start in Debian**: turn on **Settings → Linux → Chromium without its sandbox**. They refuse to run as root otherwise, as everything there does. It is off at first: without the sandbox, a harmful web page can reach whatever Otter can. A program that refuses now says so.
- **A microphone for Linux programs**: turn on **Settings → Linux → Microphone for Linux programs** for calls in a browser, dictation and recording. It is off at first, and Android asks you then. Otter opens the microphone only while a program records, and a notification says so.

### Changed

- **The phone's screen goes dark while it's only a touchpad**: after a minute without a touch on a monitor, which saves battery and the screen itself. Slide a finger and the pointer still moves, tap and the screen lights up. **Settings → Monitor** turns it off.
- **Otter comes back with the windows you had**: when Android closes it in the background, Files, Notes, Settings and the Terminal open again where they were, with the folders and the text files you had open. Linux, Windows and Android programs stay closed.
- **Programs and installers have their own icons in Files**: a Windows program shows the one in its file, and a `.deb` or `.apk` file no longer looks like a text document.
- **Windows opens only the program you chose**: Steam, and others that start along with Windows, came up each time you opened anything in Windows.
- **Linux programs open at their own size**: each window was as large as the next, whatever its program asked for. Programs that remember the size you gave them have it back, and dialogs are only as large as they need. On a phone held upright they still fill the width.
- **A window's title bar says what it has open**: the file in a Linux or Windows program, or the folder a Terminal is in, so two of them can be told apart.

### Fixed

- **A menu closes when you press outside it**: it stayed open when the mouse moved a little before you let go.
- **Notes warns you each time it can't save**: after one failed save that later worked, the next one let the window close without a word, and what you typed was lost.
- **Long titles keep their emoji**: a window title, folder name or Linux notification cut off inside an emoji showed only "�".
- **A new Debian has its security fixes**: installing it also gets what Debian fixed since its last release. If you installed Debian before, choose **Settings → Linux → Update Debian**.
- **`apt install` works right after Debian is installed**: it said "Unable to locate package" until you ran `apt update`.
- **No letters lost in Linux and Windows programs**: with the on-screen keyboard open, one went missing now and then, or came twice, while you typed fast. Its suggestions no longer join what you typed before and after Enter in a terminal.
- **Files scrolls along with the arrow keys**: past the last file you could see, the selection went on out of sight. Typing a name to jump to it did the same.
- **Open in the preview of a text file opens it** in another app. It did nothing.
- **Long copies go on while you are in another app**: Android could close Otter in the middle of one. A notification shows how far copying, moving, packing and unpacking are. What an interrupted copy left behind, hidden and at times gigabytes, is removed the next time you open its folder.
- **Right-clicking one of several selected files keeps them all**: in Files, it could drop the others, and Copy or Delete then took that one alone.
- **The list of what Files has done stays inside its window**: in a narrow one it opened half off the screen, and said that something you stopped was finished.
- **A folder of photos no longer fills the memory**: Files kept every photo you scrolled past, whole, which could take a gigabyte, and Android closes apps that use so much. It keeps small pictures now.
- **A Windows program opens at its full size beside a small window**: one that can't be resized, as many installers and older programs, fitted itself into the small one and came up cut off.
- **Windows programs keep drawing beside a larger window**: a browser, or a program built on one, stopped when another Windows program's window was at least as large. Steam's sign-in could stay blank for that reason.
- **Windows and Linux programs know how large your screen is**: started from the launcher while the on-screen keyboard was up, they took what it left for the whole screen, and some opened too small.
- **A mouse's back button goes back**: to the last folder in Files, a page in a browser, a folder in Windows' File Explorer, or a screen in an Android app. The one beside it goes forward. It minimized the window instead, or left Otter.
- **Otter rests while no Linux program plays sound**: it looked for some five times a second, also in the background, which used the battery for nothing.
- **Dark windows stay dark on a light phone**: with Otter set to Dark and the phone to light, every window was a milky grey.
- **Otter stays open when another app fails it**: pasting a picture from an app that couldn't give it, or a fault in the helper that shows Android apps, could close Otter.
- **A Linux program can make its own window larger**: GIMP does for the first picture you open, and then stayed shrunk in its window.
- **Linux programs made with Qt start without their Wayland plugin too**: one installed with `--no-install-recommends` closed at once.
- **A dialog goes with its window**: a Linux program's dialog had an icon of its own in the dock, and stayed behind when you minimized the window or moved it to another desktop.
- **LibreOffice has its own icon and name**: its windows showed as a nameless Linux program's, each with an icon of its own in the dock. Dialogs without a title have their program's name too, where some said `soffice`.
- **Long file names show whole in Files**: the bottom of the second line was cut off under an icon, and more of it with larger text.
- **Letters, sheets, slides, books and PDFs have their own icons in Files**: all of them looked like a spreadsheet.
- **A Linux program's dialog stays in front of its window**: pressing the window hid LibreOffice's questions behind it, and nothing said why it no longer answered.
- **Linux programs wider than the screen fill their window**: on an upright phone, Inkscape and others like it had empty bands above and below.
- **Every Linux program's window has minimize and maximize**: LibreOffice, GIMP and others like them now have Otter's title bar, and Firefox and programs with a toolbar for a title bar get the two buttons they lacked. Dialogs no longer show two title bars.
- **Linux programs remember their settings**: many, such as Mousepad and GNOME's, went back to their defaults each time you opened them. Starting one that runs only once brings its open window forward.
- **Linux programs that draw their own title bar have just that one**, such as Chromium, which had Otter's on top of its tabs.
- **Audacity and other Linux programs that need shared memory start**: Android has none of the older kind they ask for, so they closed at once. Otter stands in for it now.
- **VLC for Linux starts**: it refuses to run as root, as everyone is in Otter's Debian, and didn't find its plugins. Otter now starts it in a way that works, after a plain `apt install vlc`.
- **Firefox for Linux has one title bar on every phone**: on some, Otter's still sat on top of its own.
- **Type in KeePassXC and other programs built with Qt 5**: a tap in a field there never opened the on-screen keyboard.
- **Linux windows keep their place when the keyboard opens**: at times one built with Qt 5 moved to the right, with its edge cut off.
- **Buttons of Linux programs no longer open the on-screen keyboard**: each tap on a number in GNOME's Calculator did, and shrank it to make room. In programs built with GTK or Qt, such as GNOME's and KDE's, Firefox and LibreOffice, only a tap in the text does now.
- **The on-screen keyboard waits until you tap in the text**: closing or minimizing a window opened it when there was a note or a Terminal behind. With a mouse or a plugged-in keyboard you can still type at once. The same goes for closing the launcher or the notification panel.
- **Windows have their normal size when Otter starts over an open keyboard**, as when you open it from the phone's app search. They were half as tall and stayed so.
- **A screen reader can press the bell and Choose a picture**: it read them out, but pressing did nothing.

## [0.3.0] - 2027-01-01

Games and Firefox do much better, Windows takes a smaller download, and from this version on Otter tells you when a new one is out.

### Added

- **Otter tells you about new versions**: once a day it asks GitHub for its newest version, and a notification says when one is out. **Settings → Updates** shows what's new and installs it on Android. On Windows and Linux it opens the download page. Nothing installs by itself, and a switch turns the check off.
- **Faster 3D in older Windows games**: games made with Direct3D 9, as most before 2010 are, now draw with the phone's graphics chip.
- **3D in Linux programs on the graphics chip**: **Settings → Linux → 3D on the graphics chip** lets games and other programs from Debian draw with OpenGL 3.3 on the phone's own chip. On a Pixel 7, rich 3D scenes ran 2 to 8 times faster than before, and a few simple ones slower. It's off at first, as only that phone's chip has been tried.
- **Steam's games in the launcher**: a Windows game you installed through Steam is there with its own icon, and starts from it. Steam opens first if it has to.

### Changed

- **Installing Windows takes less**: Otter downloads 4.5 GB instead of 6.4 GB, and needs 6.9 GB of free space instead of 12.5 GB. It unpacks while it downloads, so it's done sooner. A stopped install goes on where it was. One that Otter 0.2 stopped starts over.

### Fixed

- **A window you bring back from the dock has the keyboard**: you can type at once, without clicking in it first.
- **Firefox for Linux opens web pages**: each page ended in "Gah. Your tab just crashed" before. Firefox keeps its sandbox. Install it with `apt install firefox-esr` in the Terminal.
- **Firefox for Linux has one title bar**: its own. Otter's sat on top of it before.
- **Linux programs without a title bar get Otter's**: some neither drew one nor asked for one, so you couldn't move or close their window.
- **Linux programs with a size of their own show whole**: a game or another program that doesn't follow its window's size was cut off at the edge. It shows smaller now, and in the middle when it's smaller than the window.
- **Resizing Windows programs**: Steam and others follow when you make their window larger or smaller, or turn the phone. They went blank or kept an older size before, and their edges were cut off.
- **Small windows show all of a Windows program**: when a program needs more room than its window has, it shows smaller instead of losing its right side.
- **Steam's own maximize button** works.
- **Windows programs on a monitor** have the monitor's scale, and the phone's when they come back.
- **Looking around in Windows games**: in games such as Counter-Strike, the mouse, the touchpad and a finger turn your view as far as you move them. The view jumped before, and stopped at the screen's edge. A game's picture also fills its window now.
- **Steam's windows belong together**: each has Steam's name and icon in the dock, and a number when there are several. Some counted as another app, `steamwebhelper.exe`, before. The same goes for other programs that show their windows through a helper.
- **Text in older Windows games**: letters in the menus of games such as Counter-Strike no longer show a piece of the letter next to them, where an "r" looked like an "n".
- **Web pages inside older Windows programs**: only the lower half of most letters showed, as in Counter-Strike's welcome text. They are whole now.
- **The mouse and your finger in menus of Windows games**: after the phone had slept for a while since its last restart, games such as Counter-Strike took no taps or clicks in their menus. Now they do, however long the phone has been on.
- **The first tap in the window of a Windows game** lands where your finger is, also when another window was in front.
- **Command Prompt's scroll bar** stays dark. It turned white each time you came back to the window.
- **What you type goes to the Windows program in front**: after another program's window closed, such as one that shows only while it starts, your typing could go to a program behind until you tapped the one in front.
- **Typing into Windows programs on the phone**: the on-screen keyboard no longer goes away by itself in programs such as Steam, and their windows no longer turn blank when it opens. The window keeps its size and slides up, so you see what you type.

## [0.2.0] - 2026-12-31

The monitor is the big one: everything you can open on the phone now opens there too, and what you have open comes along.

### Added

- **Linux, Windows and Android programs on a monitor**: they open on it like Otter's own apps, and the phone's keyboard and arrow keys type into them.
- **Android apps in windows without a computer**: if you have the app Shizuku, Otter starts the helper through it, by itself each time you open Otter.
- **The touchpad's pointer tells what a press does**: it turns into arrows at a window's edge, a bar over text and a hand over a link, as a mouse's does. Where a program draws its own pointer, only that one shows.
- **Search without accents**: `dep lao` finds "Dép Lào" in the launcher, and Settings and Files do the same.
- **Copy pictures between Linux programs**: copy part of a photo in GIMP and paste it into a document, whichever way each program is made. Long texts come along whole, too.
- **Sharp X11 programs**: a switch in **Settings → Linux** makes text in programs made for X11 as sharp as in the others. It's off at first: icons can get smaller, and a program that can't scale itself looks small.
- **Pictures go between Linux programs and Android apps**: copy a picture in GIMP and paste it into a chat, or copy one in an Android app and paste it into GIMP.
- **Drag from one Linux program into another**, such as a photo from a file manager into GIMP, with a mouse, the touchpad or a finger. Dragging inside a program, to sort a list for example, works too.
- **An Android app's window turns with it**: when a video goes full screen, or an app only works upright, its window takes that shape, and its own shape back after. Make it another shape yourself, and it stays that way.
- **Vietnamese in the Terminal**: turn on the **ấ** key in the row under it, and the keyboard's Telex puts the letters together: `ghi chus` becomes `ghi chú`. It's off at first in each Terminal, as some keyboards then hold a word back until you finish it.

### Changed

- **Your windows come along to the monitor and back**: plug one in and everything you have open moves there, still running. Unplug it and it moves back to the phone. Each screen remembers where its windows were.
- **Linux programs draw with less work**: their pictures go straight to the screen, as those of Windows programs do, which leaves more of the phone to the program and is easier on the battery.
- **Linux programs rest while you don't see them**: a minimized window, or one on another desktop, hardly draws until you come back to it.

### Fixed

- **Linux programs show all of their window**: one that needs more room than Otter gave it, such as GIMP's **Open Image**, no longer hides its buttons past the edge.
- **The touchpad's keyboard button** opens the phone's keyboard with one press, also right after you touched the monitor or put the keyboard away with Back.
- **Dragging with the touchpad** moves a Windows program by its own title bar, where it used to maximize it, and selects letters rather than whole words.
- **Vietnamese in searches**: with Telex, the letters go together in the launcher and every other search, so you can find an app by its Vietnamese name.
- **Shortcuts work over every window**: with a keyboard plugged in, the launcher, the window switcher and the rest also open over the Terminal and over Linux and Windows programs.
- **A keyboard plugged into the phone** also works on a monitor right after you touched the touchpad. Its keys went to the phone before.
- **The first key counts**: a shortcut on a plugged-in keyboard works before you touch the screen, and no green line shows around the desktop.
- **Back on a monitor** no longer sends the desktop to the phone.
- **The Terminal's row of keys on a tablet**: Esc, Tab, Ctrl and the arrows show on a large screen too, while the on-screen keyboard is open.
- **Android's own pages open on the phone while Otter is on a monitor**: allowing access to your files, choosing a picture and **Open with** used to cover the monitor, where Otter's pointer couldn't reach them. The monitor now tells you to look at your phone, and Files shows your files as soon as you're back.
- **Android apps in windows on Android 13**: the helper stopped with an error there.
- **The mouse wheel scrolls in Android apps.** It did nothing before.
- **Android apps open on the phone's screen while Otter is on a monitor**, when the helper for windows is off. They covered the whole monitor before.

## [0.1.0] - 2026-12-31

The first beta: a desktop for your Android phone. Try it, and [tell me](https://github.com/SoFluffyOS/otter/issues) what breaks.

### Added

- **A desktop**: windows you drag, snap and resize, a dock, a launcher, several desktops, notifications and shortcuts you can change.
- **One launcher for every app**: search by name, or by the command that starts a Linux program or the file name of a Windows one. Apps with the same name say whether they are from Android, Linux or Windows.
- **Files**: your phone's storage and memory cards, with tabs, previews, and trash with undo.
- **Notes**: a quick place to write, saved as you type in text files you can open in Files.
- **Terminal**: the device's own shell, with a row of keys for touch.
- **Linux**: install Debian from Settings, without root. Linux programs open in windows of their own, play their sound through the phone, and find the folders you share.
- **Windows programs**, still being tried out: install Windows 11 from Settings, and its programs open in windows of their own.
- **Android apps**: open the phone's own apps from the launcher. Still being tried out: they show in Otter windows, once you start a helper from a computer.
- **A monitor**: plug one in, and the desktop opens there while the phone becomes the touchpad.
- **Backup**: let Android back up your notes and settings. It's off until you turn it on.
- **Windows, Linux and the browser**: the same desktop in a window or a tab.
- **English and Vietnamese.**
