# 🦉 Owl3D Shift Mouse Return (Live 3D Screen Lag Workaround)

A lightweight, plug-and-play Windows utility designed to fix the severe framerate drops and stuttering in **Owl3D** when leaving your mouse cursor on the **Owl3D Shift** monitor during **Live 3D Screen** mode.

---

## ⚠️ Why This Tool Exists (The v2.8.0+ Lag Issue)

Since **Owl3D v2.8.0**, a noticeable performance issue occurs when using **Live 3D Screen** on the **Owl3D Shift** monitor:
* Whenever the Windows mouse cursor (or an overlay) remains visible on the Owl3D Shift screen, **rendering performance drops drastically**, causing heavy lag and stuttering—even on top-tier hardware.
* This slowdown is especially noticeable with the **new head-tracking 3D parallax feature**, where head movements feel sluggish and choppy as long as the cursor stays on the display.
* As soon as the cursor leaves the Owl3D Shift monitor, **full framerate and instant head-tracking 3D parallax responsiveness return immediately**.

### How This Workaround Solves It
1. **Auto-Park After 0.5s Idle:** Whenever you stop moving your mouse on the **Owl3D Shift** monitor for **500 ms (0.5 seconds)**, the cursor automatically jumps to the center of your **Primary Monitor**, instantly restoring smooth 3D playback and responsive head-tracking parallax.
2. **Instant Return to Origin:** The very millisecond you move or click your mouse again, the cursor snaps right back to its **exact previous position** on the Owl3D Shift.

---

## 🖥️ Tested Hardware

* **GPU:** ASUS ROG Astral GeForce RTX 5080
* **CPU:** AMD Ryzen 9 9950X3D
* **Display:** Owl3D Shift (Multi-monitor setup)

---

## ✨ Key Features

* **100% Plug & Play (Zero Configuration):** Automatically detects your **Owl3D Shift** display via the Windows DisplayConfig API (EDID), regardless of how many monitors you have or how Windows numbers them.
* **Multi-DPI & Multi-Resolution Ready:** Uses `PerMonitorV2` DPI awareness so cursor coordinates never drift between screens with different scaling settings (e.g., 100% vs. 125% or 150%).
* **Fullscreen Video Friendly:** Works seamlessly while watching movies or videos in fullscreen (Chrome, Edge, Firefox, Brave, Opera, VLC, mpv, MPC-HC, PotPlayer, Windows Media Player).
* **Gaming Safe:** Automatically pauses itself when a fullscreen game is active on any monitor so it never interferes with controller gameplay.
* **Lightweight & Open Source:** Built with AutoHotkey v2, using virtually 0% CPU.

---

## 📥 Installation & Usage

### Option 1: Standalone Executable (Recommended — No Installation Required)
1. Go to the **[Releases](../../releases)** section on the right side of this page.
2. Download the latest **`Owl3DMouseReturn.exe`**.
3. Double-click the file to run it (an icon will appear in your Windows system tray near the clock).

> **Note about Windows SmartScreen:** Because this is an independent, unsigned community tool, Windows may show a *"Windows protected your PC"* pop-up on first launch. Click **More info** → **Run anyway**. You can also inspect the full source code in `Owl3DMouseReturn.ahk` to verify it is completely safe.

### Option 2: Run from Source (AutoHotkey v2)
1. Install [AutoHotkey v2](https://autohotkey.com).
2. Download **`Owl3DMouseReturn.ahk`** from this repository and double-click it.

---

## ⌨️ Hotkeys & Tray Menu

You can control the tool at any time using keyboard shortcuts or by **right-clicking the tray icon** in the bottom-right corner of your taskbar:

| Shortcut / Menu Option | Action |
| :--- | :--- |
| **`Ctrl + Alt + P`** | **Pause / Resume** the automatic cursor return |
| **`Ctrl + Alt + Q`** | **Quit** and close the application completely |
| **Run at Windows Startup** *(Tray Menu)* | Toggle automatic launch whenever Windows starts |

---

## 🛠️ Customization

If you run the `.ahk` source script, you can easily adjust the idle delay at the top of the file:

```autohotkey
; Idle time in milliseconds before returning to the center of the primary screen (500 = 0.5 seconds)
IdleDelay := 500
```

---

## 🤝 Contributing & Feedback

Feel free to open an **Issue** or submit a **Pull Request** if you want to add support for additional video players or suggest improvements for the Owl3D community!
