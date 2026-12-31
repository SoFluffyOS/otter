# Otter M3 verification: a monitor and the phone as its touchpad

Checked 18 December 2026 on a Pixel 7 running Android 17 (API 37, build CP2A.260605.016) with Flutter 3.50.3 and Dart 3.14.3. No physical monitor was at hand. Every case below used Android's simulated display, turned on and off with:

```powershell
adb shell settings put global overlay_display_devices 1280x720/213   # plug in
adb shell settings put global overlay_display_devices null           # unplug
```

On this phone Android runs its own desktop on an added display: a moment after the display appears it switches it to windows, with a status bar and a taskbar. That matches what Android 16 and later do with a real monitor, so the cases below cover both the fullscreen and the windowed start.

## Results

| Case | How | What happened |
| --- | --- | --- |
| Cold attach, opened on the phone | Monitor on, then `am start --display 0` for Otter | The phone shows the touchpad. The monitor shows Otter's desktop, full screen. |
| Cold attach, opened on the monitor | Monitor on and focused, then the launcher intent (`monkey`) | Android first opened Otter's phone screen on the monitor, which left the phone without a touchpad. **Fixed in 436abea**: Otter moves its phone screen back to the phone before Dart starts, and the monitor gets the desktop. |
| Warm attach and reconnect | Otter running on the phone, monitor plugged in, three times | Otter opened on the monitor each time, full screen. Before 436abea it opened in a window shifted below the monitor's status bar, with its dock under the taskbar and Android refusing full screen. Otter now waits for a new monitor to settle (up to 0.8 s) before opening, starts its window clear of the system bars, and asks again for full screen when the window mode changes or on a click on the monitor. |
| Unplug | Monitor removed while Otter shows on it | The phone shows its own desktop again with "Overlay #1 isn't connected anymore". Plugging in again brings the monitor desktop back. |
| Unplug during launch | Removed 0.3 s after plugging in (while it settles) and 1.2 s after (while the activity starts) | No crash and no leftover window. The phone keeps its desktop. A later plug-in opens normally. |
| Phone rotation | Auto-rotate off, rotation set to landscape and back | The touchpad page fills the landscape phone. The monitor is unchanged. |
| Density | `wm density 300` on the phone, `wm density 160 -d <monitor>`, then reset | Both screens lay out again at the new size. Nothing restarts. |
| Process loss | The Otter process killed with `kill -9` while it shows on both screens | The monitor falls back to Android's empty desktop and shows nothing of Otter. Opening Otter from the phone starts both screens again. |
| Device lock | Screen off with `KEYCODE_SLEEP`, then woken to the lock screen | The monitor goes black with the screen, then shows only the system's lock clock. Otter's windows stay hidden until the phone is unlocked. |
| Input | Touchpad, Click and Right-click buttons, keyboard | Checked on 18 December before these fixes: pointer, clicks, typing, Enter and Backspace reach the monitor's desktop. |

## Programs on the monitor

Checked 31 December 2026 on the same Pixel 7, with a 2560x1440 display made by scrcpy (`scrcpy --new-display=2560x1440/240 --no-vd-system-decorations`). Since then one desktop moves between the screens, where each screen used to have its own.

| Case | How | What happened |
| --- | --- | --- |
| Programs keep running | `foot` counting in a loop, GIMP, Notepad and Android's Calculator open, then to the monitor and back | The count went on, and each program kept its window and what was in it. |
| Each screen's places | Windows arranged on the monitor, back to the phone, to the monitor again | Each window returned to where that screen had it. |
| Typing from the phone | The touchpad's keyboard and its row of keys | Letters, Enter and Backspace reach `foot`, Notepad, GIMP, Calculator and the Terminal. The up arrow brings back the last command in the Terminal. |
| Going back and forth | Ten times in a row | The same process throughout, and its memory didn't grow. |
| Stop, open there, use the phone | The touchpad's buttons and the banner on the phone | Each does what it says, with the programs still running. |
| Lock | Phone locked and unlocked while the desktop is on the monitor | The desktop is still on the monitor, and the phone is still the touchpad. |
| Android's task closed, or the monitor there first | Otter swiped away on the phone and opened again; Otter started with the monitor attached | The phone shows the touchpad, the monitor the desktop. |

An Android app on the monitor used to take the system's focus from the phone, which then said "Otter isn't responding". Its display now has a focus of its own.

## Still to check on real hardware

- A monitor over USB-C DisplayPort Alt Mode and through a powered hub with a mouse and keyboard.
- Sound during the move, and a touch screen as the monitor.
- Whether a real monitor settles within 0.8 s. If Otter opens in a window, a click on the monitor with a mouse asks for full screen again.
- A phone without Android's desktop on added displays, where the monitor only mirrors. Otter says so and stays on the phone; this was checked in code and tests, not on a device.
