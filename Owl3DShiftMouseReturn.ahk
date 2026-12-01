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
WasLButtonDown := false
LastWinTitle := ""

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
    global IsIdle, IsWakingUp, IsPaused, OldX, OldY, ParkedX, ParkedY, ParkTimestamp, LastMouseIdle, IdleDelay, WasLButtonDown, LastWinTitle
    if (IsPaused)
        return

    DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
    MouseGetPos(&CurrentX, &CurrentY)
    CurrentMouseIdle := A_TimeIdleMouse

    lBtnDown := GetKeyState("LButton", "P")
    curTitle := ""
    try {
        activeHwnd := WinGetID("A")
        if (activeHwnd)
            curTitle := WinGetTitle(activeHwnd)
    } catch {
        curTitle := ""
    }

    if ((lBtnDown && !WasLButtonDown) || (curTitle != "" && curTitle != LastWinTitle)) {
        IsIdle := false
        IsWakingUp := false
        LastWinTitle := curTitle
    }
    WasLButtonDown := lBtnDown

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
    if (lBtnDown || GetKeyState("RButton", "P") || GetKeyState("MButton", "P")) {
        return
    }

    ; 4. If the user hasn't touched anything for the set delay
    if (A_TimeIdlePhysical >= IdleDelay) {
        owlMonitor := FindOwl3DMonitor()
        if (owlMonitor = 0) {
            return
        }

        if (IsFullscreenGame() || !ShouldParkOnYouTube(owlMonitor)) {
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

; ============================================================================
; SECTION YOUTUBE : Retour UNIQUEMENT si une vidéo YouTube est en plein écran
; ============================================================================
ShouldParkOnYouTube(owlMonitor) {
    try {
        hwnd := WinGetID("A")
    } catch {
        return false
    }
    if (!hwnd)
        return false

    processName := ""
    title := ""
    try {
        processName := WinGetProcessName(hwnd)
        title := WinGetTitle(hwnd)
    } catch {
        return false
    }

    if (!YT_IsBrowser(processName))
        return true

    ; Si la fenêtre ne concerne pas YouTube, on ne bloque pas
    if (!InStr(title, "YouTube"))
        return true

    ; Bloque accueil, abonnements, recherche et studio
    if (YT_IsBlockedTitle(title, hwnd, processName))
        return false

    ; Vérifie que la fenêtre est bien en plein écran sur l'écran cible
    if (!IsWindowFullscreenOnMonitor(hwnd, owlMonitor))
        return false

    ; Autorise uniquement si le titre correspond à une vidéo YouTube
    return YT_IsVideoTitle(title)
}

YT_IsBlockedTitle(title, hwnd := 0, processName := "") {
    if (InStr(title, "Abonnements") || InStr(title, "Subscriptions") || InStr(title, "Studio"))
        return true
    ; Accueil YouTube ("YouTube", "(3) YouTube", "YouTube - Navigateur")
    if (RegExMatch(title, "i)^\s*(\(\d+\)\s*)?YouTube(\s*[-–—].*)?$"))
        return true
    ; Recherche YouTube ("terme - YouTube")
    if (InStr(title, " - YouTube") || InStr(title, " – YouTube") || InStr(title, " — YouTube")) {
        if (hwnd) {
            url := GetBrowserURL(hwnd, processName)
            if (url != "" && (InStr(url, "/results") || InStr(url, "search_query=")))
                return true
        }
    }
    return false
}

YT_IsVideoTitle(title) {
    return InStr(title, "YouTube")
        && !InStr(title, "Abonnements")
        && !InStr(title, "Subscriptions")
        && !InStr(title, "Studio")
        && !RegExMatch(title, "i)^\s*(\(\d+\)\s*)?YouTube(\s*[-–—].*)?$")
}

YT_IsBrowser(processName) {
    return (processName = "chrome.exe"
         || processName = "msedge.exe"
         || processName = "firefox.exe"
         || processName = "brave.exe"
         || processName = "opera.exe"
         || processName = "ApplicationFrameHost.exe")
}

IsWindowFullscreenOnMonitor(hwnd, targetMonitor) {
    try {
        topHwnd := DllCall("user32\GetAncestor", "ptr", hwnd, "uint", 2, "ptr")
        targetHwnd := topHwnd ? topHwnd : hwnd

        WinGetPos(&x, &y, &w, &h, targetHwnd)
        MonitorGet(targetMonitor, &mLeft, &mTop, &mRight, &mBottom)
        tol := 3
        return (x <= mLeft + tol && y <= mTop + tol && (x + w) >= mRight - tol && (y + h) >= mBottom - tol)
    } catch {
        return false
    }
}

; Reads the active address bar URL via Windows UI Automation without touching the clipboard
GetBrowserURL(hwnd, processName) {
    static UIA := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
    try {
        topHwnd := DllCall("user32\GetAncestor", "ptr", hwnd, "uint", 2, "ptr")
        targetHwnd := topHwnd ? topHwnd : hwnd

        ComCall(6, UIA, "ptr", targetHwnd, "ptr*", &root := 0)
        if (!root)
            return ""

        ; Condition: ControlType = UIA_EditControlTypeId (50004)
        propVal := Buffer(24, 0)
        NumPut("ushort", 3, propVal, 0) ; VT_I4
        NumPut("int", 50004, propVal, 8)
        ComCall(23, UIA, "int", 30003, "ptr", propVal, "ptr*", &cond := 0)

        ; FindAll (TreeScope_Descendants = 4)
        ComCall(6, root, "int", 4, "ptr", cond, "ptr*", &arr := 0)
        ComCall(3, arr, "int*", &len := 0)

        url := ""
        Loop len {
            ComCall(4, arr, "int", A_Index - 1, "ptr*", &el := 0)
            ; GetCurrentPropertyValue (UIA_ValueValuePropertyId = 30045)
            val := Buffer(24, 0)
            ComCall(10, el, "int", 30045, "ptr", val)
            if (NumGet(val, 0, "ushort") = 8) { ; VT_BSTR
                strPtr := NumGet(val, 8, "ptr")
                if (strPtr) {
                    candidate := StrGet(strPtr, "UTF-16")
                    DllCall("oleaut32\SysFreeString", "ptr", strPtr)
                    if (InStr(candidate, "youtube.com") || InStr(candidate, "/watch") || InStr(candidate, "watch=") || InStr(candidate, "/shorts") || InStr(candidate, "search_query")) {
                        url := candidate
                        ObjRelease(el)
                        break
                    }
                }
            }
            ObjRelease(el)
        }
        ObjRelease(arr)
        ObjRelease(cond)
        ObjRelease(root)
        return url
    }
    return ""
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
    } catch {
        return false
    }
    return false
}