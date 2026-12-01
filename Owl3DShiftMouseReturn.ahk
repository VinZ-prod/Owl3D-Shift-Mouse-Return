#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent
InstallMouseHook()
InstallKeybdHook()

; Force Per-Monitor DPI Awareness
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
CoordMode("Mouse", "Screen")

; --- SETTINGS ---
; Idle time in milliseconds before parking the cursor (500 = 0.5 seconds)
IdleDelay := 500 

; List of web browsers and video players allowed in fullscreen
VideoApps := ["chrome.exe", "msedge.exe", "firefox.exe", "brave.exe", "opera.exe", "vlc.exe", "mpv.exe", "mpc-hc64.exe", "PotPlayerMini64.exe", "ApplicationFrameHost.exe"]

; --- INTERNAL VARIABLES ---
IsIdle := false
IsWakingUp := false
IsPaused := false
OldX := 0
OldY := 0
ParkedX := 0
ParkedY := 0
ParkTimestamp := 0
LastMouseIdle := 0

SetupTrayMenu()
SetTimer(CheckMouse, 10)

; --- HOTKEYS ---
; Ctrl + Alt + P : Pause or Resume the script
^!p::TogglePause()

; Ctrl + Alt + Q : Quit the application completely
^!q::ExitApp()

TogglePause(*) {
    global IsPaused, IsIdle, IsWakingUp
    IsPaused := !IsPaused
    IsIdle := false
    IsWakingUp := false
    if (IsPaused) {
        A_TrayMenu.Check("Pause Script (Ctrl+Alt+P)")
        TrayTip("Owl3D Mouse Return is now PAUSED.", "Owl3D Shift Helper", 1)
    } else {
        A_TrayMenu.Uncheck("Pause Script (Ctrl+Alt+P)")
        TrayTip("Owl3D Mouse Return is now ACTIVE.", "Owl3D Shift Helper", 1)
    }
}

SetupTrayMenu() {
    A_TrayMenu.Delete()
    A_TrayMenu.Add("Pause Script (Ctrl+Alt+P)", TogglePause)
    A_TrayMenu.Add("Run at Windows Startup", ToggleStartup)
    if (FileExist(A_Startup "\Owl3DMouseReturn.lnk"))
        A_TrayMenu.Check("Run at Windows Startup")
    A_TrayMenu.Add()
    A_TrayMenu.Add("Exit (Ctrl+Alt+Q)", (*) => ExitApp())
}

ToggleStartup(*) {
    lnkPath := A_Startup "\Owl3DMouseReturn.lnk"
    if (FileExist(lnkPath)) {
        FileDelete(lnkPath)
        A_TrayMenu.Uncheck("Run at Windows Startup")
        TrayTip("Removed from Windows Startup.", "Owl3D Shift Helper", 1)
    } else {
        FileCreateShortcut(A_ScriptFullPath, lnkPath)
        A_TrayMenu.Check("Run at Windows Startup")
        TrayTip("Added to Windows Startup.", "Owl3D Shift Helper", 1)
    }
}

CheckMouse() {
    global IsIdle, IsWakingUp, IsPaused, OldX, OldY, ParkedX, ParkedY, ParkTimestamp, LastMouseIdle, IdleDelay
    if (IsPaused)
        return

    DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
    MouseGetPos(&CurrentX, &CurrentY)
    CurrentMouseIdle := A_TimeIdleMouse

    ; 1. Persistent Wake-Up: Keep forcing the cursor back to OldX/OldY until Windows confirms arrival on the Shift
    if (IsWakingUp) {
        DllCall("SetCursorPos", "int", OldX, "int", OldY)
        MouseGetPos(&VerifyX, &VerifyY)
        if (Abs(VerifyX - OldX) <= 15 && Abs(VerifyY - OldY) <= 15) {
            IsWakingUp := false
            LastMouseIdle := A_TimeIdleMouse
        }
        return
    }

    ; 2. If the mouse is parked at the center of the primary monitor
    if (IsIdle) {
        if ((A_TickCount - ParkTimestamp) > 20) {
            if (CurrentMouseIdle < LastMouseIdle || CurrentMouseIdle < 20 || Abs(CurrentX - ParkedX) > 3 || Abs(CurrentY - ParkedY) > 3) {
                IsIdle := false
                IsWakingUp := true
                DllCall("SetCursorPos", "int", OldX, "int", OldY)
                return
            }
        } else {
            ParkedX := CurrentX
            ParkedY := CurrentY
        }
        LastMouseIdle := CurrentMouseIdle
        return
    }

    LastMouseIdle := CurrentMouseIdle

    ; 3. Do not park the cursor if Left, Right, or Middle mouse button is held down (highlighting text / dragging)
    if (GetKeyState("LButton", "P") || GetKeyState("RButton", "P") || GetKeyState("MButton", "P")) {
        return
    }

    ; 4. If the user hasn't touched anything for the set delay
    if (A_TimeIdlePhysical >= IdleDelay) {
        if (IsFullscreenGame() || IsYouTubeSubscriptions()) {
            return
        }

        owlMonitor := FindOwl3DMonitor()
        if (owlMonitor = 0) {
            return
        }

        try {
            MonitorGet(owlMonitor, &OwlLeft, &OwlTop, &OwlRight, &OwlBottom)
        } catch {
            return
        }
        
        ; Check if the mouse is inside the Owl3D Shift (and not on the primary monitor)
        if (owlMonitor != MonitorGetPrimary() && CurrentX >= OwlLeft && CurrentX < OwlRight && CurrentY >= OwlTop && CurrentY < OwlBottom) {
            OldX := CurrentX
            OldY := CurrentY
            
            ; Calculate the exact center of the primary monitor
            MonitorGet(MonitorGetPrimary(), &PrimLeft, &PrimTop, &PrimRight, &PrimBottom)
            CenterX := PrimLeft + ((PrimRight - PrimLeft) // 2)
            CenterY := PrimTop + ((PrimBottom - PrimTop) // 2)
            
            Loop 4 {
                DllCall("SetCursorPos", "int", CenterX, "int", CenterY)
                MouseGetPos(&ParkedX, &ParkedY)
                if (Abs(ParkedX - CenterX) <= 2 && Abs(ParkedY - CenterY) <= 2)
                    break
            }
            
            ParkTimestamp := A_TickCount
            LastMouseIdle := A_TimeIdleMouse
            IsIdle := true
        }
    }
}

; Automatically detects the Owl3D Shift monitor number via Windows API (EDID)
FindOwl3DMonitor() {
    static lastCheck := 0
    static foundMonitor := 0

    if (A_TickCount - lastCheck < 5000 && foundMonitor != 0)
        return foundMonitor

    lastCheck := A_TickCount
    foundMonitor := 0

    DllCall("user32\GetDisplayConfigBufferSizes", "uint", 2, "uint*", &numPaths := 0, "uint*", &numModes := 0)
    if (numPaths = 0)
        return 0

    paths := Buffer(numPaths * 72, 0)
    modes := Buffer(numModes * 64, 0)
    if (DllCall("user32\QueryDisplayConfig", "uint", 2, "uint*", &numPaths, "ptr", paths, "uint*", &numModes, "ptr", modes, "ptr", 0) != 0)
        return 0

    Loop numPaths {
        offset := (A_Index - 1) * 72
        adapterLow := NumGet(paths, offset + 20, "uint")
        adapterHigh := NumGet(paths, offset + 24, "int")
        targetId := NumGet(paths, offset + 28, "uint")

        targetName := Buffer(420, 0)
        NumPut("int", 2, targetName, 0)
        NumPut("uint", 420, targetName, 4)
        NumPut("uint", adapterLow, targetName, 8)
        NumPut("int", adapterHigh, targetName, 12)
        NumPut("uint", targetId, targetName, 16)

        if (DllCall("user32\DisplayConfigGetDeviceInfo", "ptr", targetName) = 0) {
            monitorName := StrGet(targetName.Ptr + 36, 64, "UTF-16")
            if (InStr(monitorName, "Owl3D") || InStr(monitorName, "Shift")) {
                sourceId := NumGet(paths, offset + 8, "uint")
                sourceName := Buffer(84, 0)
                NumPut("int", 1, sourceName, 0)
                NumPut("uint", 84, sourceName, 4)
                NumPut("uint", adapterLow, sourceName, 8)
                NumPut("int", adapterHigh, sourceName, 12)
                NumPut("uint", sourceId, sourceName, 16)

                if (DllCall("user32\DisplayConfigGetDeviceInfo", "ptr", sourceName) = 0) {
                    displayName := StrGet(sourceName.Ptr + 20, 32, "UTF-16")
                    Loop MonitorGetCount() {
                        if (MonitorGetName(A_Index) = displayName) {
                            foundMonitor := A_Index
                            return foundMonitor
                        }
                    }
                }
            }
        }
    }
    return 0
}

; Checks if the active browser window is on the YouTube Subscriptions feed
IsYouTubeSubscriptions() {
    global VideoApps
    try {
        hwnd := WinGetID("A")
        if (!hwnd)
            return false

        processName := WinGetProcessName(hwnd)
        isBrowser := false
        for app in VideoApps {
            if (processName = app && app != "vlc.exe" && app != "mpv.exe" && app != "mpc-hc64.exe" && app != "PotPlayerMini64.exe") {
                isBrowser := true
                break
            }
        }
        if (!isBrowser)
            return false

        title := WinGetTitle(hwnd)
        if (RegExMatch(title, "i)(\(\d+\)\s*)?(Abonnements|Subscriptions)\s*[-–—]\s*YouTube") || InStr(title, "youtube.com/feed/subscriptions")) {
            return true
        }
    }
    return false
}

; Checks if the fullscreen window is a game (excluding video players and browsers)
IsFullscreenGame() {
    global VideoApps
    try {
        hwnd := WinGetID("A")
        if (!hwnd)
            return false
        
        winClass := WinGetClass(hwnd)
        if (winClass = "Progman" || winClass = "WorkerW")
            return false

        processName := WinGetProcessName(hwnd)
        for app in VideoApps {
            if (processName = app)
                return false
        }

        WinGetPos(&x, &y, &w, &h, hwnd)
        Loop MonitorGetCount() {
            MonitorGet(A_Index, &mLeft, &mTop, &mRight, &mBottom)
            if (x <= mLeft && y <= mTop && (x + w) >= mRight && (y + h) >= mBottom) {
                return true
            }
        }
    }
    return false
}