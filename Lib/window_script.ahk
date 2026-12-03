; ============================================================
; window_script.ahk  -  windows, virtual desktops, macro-key targets, wheel tabs
; #Included by Hyperkey.ahk. Functions only.
; ============================================================

IsShellWin(h) {
    try {
        cls := WinGetClass(h)
        return (cls = "Progman" || cls = "WorkerW" || cls = "Shell_TrayWnd" || cls = "Shell_SecondaryTrayWnd")
    }
    return true
}

; Desktop or an Explorer file window (Shift+right-click gives the extended menu there)
IsExplorerWin(h) {
    try {
        cls := WinGetClass(h)
        return (cls = "Progman" || cls = "WorkerW" || cls = "CabinetWClass" || cls = "ExploreWClass")
    }
    return false
}

RestoreAllMinimized() {
    try
        vdm := ComObject("{AA509086-5CA9-4C25-8F95-589D3C07B48A}", "{A5CD92FF-29BE-454C-8D04-D82879FB3F1B}")
    catch
        vdm := ""
    toRestore := []
    for hwnd in WinGetList() {
        try {
            if WinGetMinMax(hwnd) != -1
                continue
            if WinGetTitle(hwnd) = ""
                continue
            if IsShellWin(hwnd)
                continue
            ex := WinGetExStyle(hwnd)
            if (ex & 0x80) && !(ex & 0x40000)
                continue
            if DllCall("GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr")
                continue
            if vdm {
                ComCall(3, vdm, "Ptr", hwnd, "Int*", &onCurrent := 0)
                if !onCurrent
                    continue
            }
            toRestore.Push(hwnd)
        }
    }
    i := toRestore.Length
    while i >= 1 {
        try WinRestore(toRestore[i])
        i--
    }
}

MinimizeOthers(keep := 0) {
    try
        vdm := ComObject("{AA509086-5CA9-4C25-8F95-589D3C07B48A}", "{A5CD92FF-29BE-454C-8D04-D82879FB3F1B}")
    catch
        vdm := ""
    active := keep ? keep : WinExist("A")
    for hwnd in WinGetList() {
        try {
            if hwnd = active
                continue
            if WinGetMinMax(hwnd) = -1
                continue
            if WinGetTitle(hwnd) = ""
                continue
            if IsShellWin(hwnd)
                continue
            ex := WinGetExStyle(hwnd)
            if (ex & 0x80) && !(ex & 0x40000)
                continue
            if DllCall("GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr")
                continue
            if vdm {
                ComCall(3, vdm, "Ptr", hwnd, "Int*", &onCurrent := 0)
                if !onCurrent
                    continue
            }
            WinMinimize(hwnd)
        }
    }
}

SnapWin(h, key, monitor := false) {
    if (!h || IsShellWin(h))
        return
    if (WinGetMinMax(h) = -1)
        WinRestore h
    if !WinActive(h) {
        WinActivate h
        WinWaitActive h, , 1
    }
    SendLifted(monitor ? "#+{" key "}" : "#{" key "}")
}

; ---------- virtual desktops ----------
CurrentDesktop(&count) {
    count := 0
    DllCall("ProcessIdToSessionId", "UInt", DllCall("GetCurrentProcessId"), "UInt*", &sid := 0)
    base := "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\"
    for path in [base "VirtualDesktops", base "SessionInfo\" sid "\VirtualDesktops"] {
        try {
            ids := RegRead(path, "VirtualDesktopIDs")
            cur := RegRead(path, "CurrentVirtualDesktop")
        } catch {
            continue
        }
        ids := RegExReplace(ids, "^0x")
        cur := RegExReplace(cur, "^0x")
        if (ids = "" || cur = "")
            continue
        pos := InStr(ids, cur)
        if !pos
            continue
        count := StrLen(ids) // 32
        return (pos - 1) // 32 + 1
    }
    return 0
}

GoDesktop(n) {
    cur := CurrentDesktop(&cnt)
    if !cur {
        Loop 9 {
            SendLifted("#^{Left}")
            Sleep 50
        }
        Loop n - 1 {
            SendLifted("#^{Right}")
            Sleep 50
        }
        return
    }
    target := cnt ? Min(n, cnt) : n
    diff := target - cur
    Loop Abs(diff) {
        SendLifted(diff > 0 ? "#^{Right}" : "#^{Left}")
        Sleep 60
    }
}

; ◇ + wheel: previous / next tab where there are tabs, otherwise previous / next window of that program
TabWheel(dir) {
    global LastTabTick
    MouseGetPos(, , &hwnd)
    cls := ""
    exe := ""
    try {
        cls := WinGetClass(hwnd)
        exe := WinGetProcessName(hwnd)
    }
    if (cls = "Shell_TrayWnd" || cls = "Shell_SecondaryTrayWnd" || IsShellWin(hwnd))
        return
    if (A_TickCount - LastTabTick < TabScrollDelay)
        return
    LastTabTick := A_TickCount
    if !WinActive(hwnd)
        WinActivate hwnd
    tabbed := InStr("," TabWheelApps ",", "," exe ",") && !(exe = "explorer.exe" && cls != "CabinetWClass")
    if !tabbed {
        ChordSend("^!#+", dir < 0 ? "Left" : "Right")
        return
    }
    if (exe = "notepad.exe" || exe = "explorer.exe")
        Send (dir < 0 ? "^+{Tab}" : "^{Tab}")
    else
        Send (dir < 0 ? "^{PgUp}" : "^{PgDn}")
}
; ---------- macro keys ----------
MacroKey(n) {
    if (n = 1) {
        if WinActive("ahk_exe notepad.exe") {
            WinMinimize "A"
        } else if (hwnd := WinExist("ahk_exe notepad.exe")) {
            if (WinGetMinMax(hwnd) = -1)
                WinRestore hwnd
            WinActivate hwnd
        } else {
            Run "notepad.exe"
        }
    } else {
        GoDesktop(n - 1)
    }
}