#Requires AutoHotkey v2.0
; ============================================================
; system_script.ahk
; Hyperkey housekeeping: tooltips, sounds toggle, on/off switch, Awake, tray icon, restart, Notepad helpers.
; Included by Hyperkey.ahk (#Include). Functions only, no hotkeys: each one is called from Hyperkey.ahk.
; Uses globals and helpers that live in Hyperkey.ahk / Hyperkey_lib.ahk, so it is not meant to run on its own.
; ============================================================

; ============================================================
; FUNCTIONS
; ============================================================
HkTip(msg, ms := 1500) {
    ToolTip msg, 20, 20, 8
    SetTimer () => ToolTip("", , , 8), -ms
}

ToggleSounds() {
    global SoundsOn
    SoundsOn := !SoundsOn
    HkTip("Sounds " (SoundsOn ? "ON" : "off"), 900)
    if SoundsOn
        PleasantBeep()
}

; ◇End: every mapping on / off, stuck keys cleared on both sides of the switch
ToggleAll() {
    global Disabled
    Disabled := !Disabled
    if Disabled
        EscAll()
    ReleaseAllKeys()
    PlayWin(Disabled ? "Speech Off.wav" : "Speech On.wav", Disabled ? 500 : 1000, 120)
    ToolTip "Hyperkey " (Disabled ? "OFF" : "ON"), 20, 20, 9
    SetTimer () => ToolTip("", , , 9), -900
}

; ◇A: keep the computer and screen awake (toggle)
ToggleAwake() {
    global Awake, AwakeBar
    Awake := !Awake
    DllCall("SetThreadExecutionState", "UInt", Awake ? 0x80000003 : 0x80000000)
    if Awake {
        AwakeBar := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x08000000")
        AwakeBar.BackColor := "FFB000"
        AwakeBar.Show("x0 y0 w" A_ScreenWidth " h3 NoActivate")
        SetHyperIcon(true)
        A_IconTip := "Hyperkey - Awake ON"
        PlayWin("Windows Information Bar.wav", 1000, 80)
        if (AwakeHours > 0)
            SetTimer AwakeTimeout, -AwakeHours * 3600000
    } else {
        try AwakeBar.Destroy()
        AwakeBar := ""
        SetHyperIcon(false)
        A_IconTip := "Hyperkey"
        SetTimer AwakeTimeout, 0
        PlayWin("Speech Off.wav", 660, 90)
    }
    HkTip("Awake " (Awake ? "ON" : "off"), 1000)
}

AwakeTimeout() {
    if Awake
        ToggleAwake()
}

; Tray icon: the ❖ symbol, white normally, amber while awake is on
SetHyperIcon(awakeOn) {
    static offIco := A_Temp "\Hyperkey_off.ico", onIco := A_Temp "\Hyperkey_awake.ico", made := false
    if !made {
        made := true
        try MakeHyperIcon(offIco, "F2F2F2")
        try MakeHyperIcon(onIco, "FFB000")
    }
    try TraySetIcon(awakeOn ? onIco : offIco)
}

; ❖Esc: clear keys, close other scripts from this folder, restart PowerToys + Explorer, reload Hyperkey
RestartShell() {
    ReleaseAllKeys()
    HkTip("Restarting PowerToys, Explorer and Hyperkey...", 6000)
    PlayWin("Speech Off.wav", 660, 90)
    CloseSiblingScripts()

    pt := PowerToysExe
    if (pt = "" || !FileExist(pt)) {
        pt := ""
        try pt := ProcessGetPath("PowerToys.exe")
    }
    if (pt = "" || !FileExist(pt)) {
        pt := ""
        for p in [EnvGet("LocalAppData") "\PowerToys\PowerToys.exe", A_ProgramFiles "\PowerToys\PowerToys.exe"] {
            if FileExist(p) {
                pt := p
                break
            }
        }
    }

    try RunWait 'taskkill /f /t /im PowerToys.exe', , "Hide"
    try RunWait 'taskkill /f /im explorer.exe', , "Hide"

    Loop 20 {
        Sleep 250
        if ProcessExist("explorer.exe")
            break
    }
    if !ProcessExist("explorer.exe") {
        try Run "explorer.exe"
    }

    Sleep 800
    if (pt != "") {
        try Run '"' pt '"'
    } else {
        HkTip("PowerToys not found: set PowerToysExe in the config", 3000)
    }
    PlayWin("Speech On.wav", 1000, 100)
    Sleep 400
    Reload
}

; closes any other AutoHotkey script whose path is inside this script's folder (Lib included)
CloseSiblingScripts() {
    me := ProcessExist()
    try {
        for p in ComObjGet("winmgmts:").ExecQuery("SELECT ProcessId, CommandLine FROM Win32_Process WHERE Name LIKE 'AutoHotkey%'") {
            cl := ""
            try cl := p.CommandLine
            if (p.ProcessId != me && cl != "" && InStr(cl, A_ScriptDir))
                try ProcessClose(p.ProcessId)
        }
    }
}

; ❖N: open the file(s) selected in Explorer / on the desktop in Notepad, or a selected file path
OpenInNotepad() {
    saved := ClipboardAll()
    A_Clipboard := ""
    SendLifted("^c")
    txt := ClipWait(0.7) ? A_Clipboard : ""
    A_Clipboard := saved
    n := 0
    for line in StrSplit(txt, "`n", "`r") {
        p := Trim(line, ' "`t')
        if (p = "" || RegExMatch(p, "[*?<>|]"))
            continue
        a := FileExist(p)
        if (a = "" || InStr(a, "D"))
            continue
        Run 'notepad.exe "' p '"'
        n++
        if (n >= 10)
            break
    }
    if !n
        HkTip("No file selected")
}

; ❖R: in Notepad, save the file, then open it with its default program (.html > browser, .ahk > AutoHotkey ...)
; A file inside Lib\Addendum is not run: Hyperkey reloads instead, so the new code goes live.
; An unsaved "Untitled" file can't be run: Ctrl+S opens the Save dialog and nothing more happens.
RunInNotepad() {
    if !InNotepad()
        return
    SendLifted("^s")
    Sleep 400
    if WinExist("ahk_class #32770")          ; Save As dialog still open: the file had no name yet
        return
    t := WinGetTitle("A")                    ; "name.ext - Notepad", maybe with a leading "*" or other suffixes
    name := RegExReplace(t, "^\*|\s+-\s+(Notepad|Editor).*$")
    pid := WinGetPID("A")
    path := ""
    try {                                    ; the command line of a Notepad that was opened with a file path
        for p in ComObjGet("winmgmts:").ExecQuery("SELECT CommandLine FROM Win32_Process WHERE ProcessId=" pid)
            path := p.CommandLine
        if RegExMatch(path, 'i)notepad(?:\.exe)?"?\s+(?:"([^"]+)"|(\S.*))$', &m)
            path := Trim(m[1] != "" ? m[1] : m[2], ' "')
        else
            path := ""
    }
    if (path = "" || !FileExist(path)) {     ; fall back: the file name in the title, looked up in the usual folders
        for d in [A_Desktop, A_MyDocuments, A_ScriptDir, A_ScriptDir "\Lib\Addendum", A_ScriptDir "\Lib", EnvGet("USERPROFILE") "\Downloads"] {
            if FileExist(d "\" name) {
                path := d "\" name
                break
            }
        }
    }
    if (path = "") {
        HkTip("Couldn't work out the file path: " name, 2500)
        return
    }
    if (InStr(path, A_ScriptDir "\Lib\Addendum\") = 1) {      ; an addendum file: apply it by reloading Hyperkey
        HkTip("Addendum saved: reloading Hyperkey...", 1500)
        Sleep 300
        Reload
        return
    }
    try Run '"' path '"'
    catch
        HkTip("No default program for " name, 2000)
}
