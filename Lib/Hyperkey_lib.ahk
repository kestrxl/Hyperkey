; ============================================================
; Hyperkey_lib.ahk  -  shared helpers for Hyperkey.ahk
; #Included by Hyperkey.ahk. Functions only - don't run this file by itself.
; The settings it uses are globals that Hyperkey.ahk fills in from Hyperkey_config.txt.
; ============================================================

; the config sits next to Hyperkey.ahk (or one folder up when a Lib script is run on its own)
ConfigPath() => FileExist(A_ScriptDir "\Hyperkey_config.txt") ? A_ScriptDir "\Hyperkey_config.txt" : A_ScriptDir "\..\Hyperkey_config.txt"

; ---------- config file ----------
; Key lines look like:   ◇N        Description        (◇ = Meta, ❖ = Hyper, (^) (!) (#) (+) () = plain modifiers)
; Each is stored as  "key|mod"  with mod = m, h, n (none), ^ ! # +   in CfgK (on) and CfgList (all, for the help popup)
LoadConfig() {
    global CfgS, CfgK, CfgD, CfgList
    file := ConfigPath()
    if !FileExist(file) {
        MsgBox "Config file not found:`n" file "`n`nPut Hyperkey_config.txt next to Hyperkey.ahk.", "Hyperkey", 16
        ExitApp
    }
    CfgS := Map()
    CfgK := Map()
    CfgD := Map()
    CfgList := []
    sect := ""
    cat := ""
    symM := Chr(0x25C7)
    symH := Chr(0x2756)
    rx := "^(;?)\s*(" symM "|" symH "|\(([\^!#+]*)\))(\S+)\s*(.*)$"
    for line in StrSplit(FileRead(file, "UTF-8"), "`n", "`r") {
        line := Trim(line)
        if (line = "")
            continue
        if RegExMatch(line, "^\[(.+)\]$", &m) {
            sect := StrLower(m[1])
            continue
        }
        if (sect = "settings") {
            if (SubStr(line, 1, 1) != ";" && RegExMatch(line, "^(\w+)\s*=\s*(.*?)\s*(?:\s;.*)?$", &m))
                CfgS[StrLower(m[1])] := ExpandEnv(m[2])
        } else if (sect = "keys") {
            if (SubStr(line, 1, 2) = "==") {
                cat := Trim(SubStr(line, 3))
            } else if RegExMatch(line, rx, &k) {
                mod := (k[2] = symM) ? "m" : (k[2] = symH) ? "h" : (k[3] = "" ? "n" : k[3])
                key := CfgNorm(k[4])
                on := (k[1] = "")
                CfgList.Push({cat: cat, mod: mod, key: key, raw: k[4], desc: k[5], on: on})
                if on {
                    CfgK[key "|" mod] := true
                    CfgD[key "|" mod] := k[5]
                }
            }
        }
    }
}

; shifted characters and alternate names -> the one key name used everywhere
CfgNorm(k) {
    static ch := Map(":", ";", "_", "-", "+", "=", "|", "\", "{", "[", "}", "]", '"', "'", "<", ",", ">", "."
        , "?", "/", "~", "``", "(", "9", ")", "0", "!", "1", "@", "2", "#", "3", "$", "4", "%", "5", "^", "6"
        , "&", "7", "*", "8")
    static wd := Map("escape", "esc", "del", "delete", "ins", "insert", "pageup", "pgup", "pagedown", "pgdn"
        , "pgdown", "pgdn", "scroll", "scrolllock", "prtsc", "printscreen", "return", "enter"
        , "lbutton", "lb", "rbutton", "rb", "mbutton", "mb", "xbutton1", "m4", "xbutton2", "m5")
    k := StrLower(k)
    if ch.Has(k)
        return ch[k]
    return wd.Has(k) ? wd[k] : k
}

ExpandEnv(s) {
    Loop 6 {
        if !RegExMatch(s, "%(\w+)%", &m)
            break
        v := (m[1] = "ScriptDir") ? A_ScriptDir : EnvGet(m[1])
        s := StrReplace(s, m[0], v)
    }
    return s
}

CfgStr(name, def := "") => CfgS.Has(StrLower(name)) ? CfgS[StrLower(name)] : def

CfgNum(name, def := 0) {
    v := CfgStr(name, "")
    return IsNumber(v) ? Number(v) : def
}

KeyOn(tok) => CfgK.Has(StrLower(tok))

; Relative paths are relative to the script folder
ScriptPath(p) => RegExMatch(p, "^([A-Za-z]:|\\\\)") ? p : A_ScriptDir "\" p

; ---------- context helpers ----------
InOutlook() => WinActive("ahk_exe OUTLOOK.EXE")
InExcel()   => WinActive("ahk_exe EXCEL.EXE")
InWord()    => WinActive("ahk_exe WINWORD.EXE")
InPpt()     => WinActive("ahk_exe POWERPNT.EXE")
InTeams()   => (WinActive("ahk_exe ms-teams.exe") || WinActive("ahk_exe Teams.exe"))
InZoom()    => WinActive("ahk_exe Zoom.exe")
InNotepad() => WinActive("ahk_exe notepad.exe")
InChrome()  => WinActive("ahk_exe chrome.exe")
InBrowser() => (WinActive("ahk_exe chrome.exe") || WinActive("ahk_exe msedge.exe") || WinActive("ahk_exe firefox.exe"))
ShiftOn()   => GetKeyState("Shift", "P")

; ---------- sending ----------
NoShift() {
    t := A_TickCount
    while (GetKeyState("Shift", "P") && A_TickCount - t < 2000)
        Sleep 10
}

; Sends keys with Shift lifted (if physically held), then puts Shift back only if still down.
SendLifted(keys) {
    sh := GetKeyState("Shift", "P")
    if sh
        SendEvent "{Blind}{LShift up}{RShift up}"
    SendEvent keys
    if (sh && GetKeyState("Shift", "P"))
        SendEvent "{Blind}{LShift down}"
}

; Types literal text without Shift altering it.
TypeText(s) {
    sh := GetKeyState("Shift", "P")
    if sh
        SendEvent "{Blind}{LShift up}{RShift up}"
    SendText s
    if (sh && GetKeyState("Shift", "P"))
        SendEvent "{Blind}{LShift down}"
}

PlainClick(btn := "Left", n := 1) {
    sh := GetKeyState("Shift", "P")
    if sh
        SendEvent "{Blind}{LShift up}{RShift up}"
    Click(n > 1 ? String(n) : btn)
    if (sh && GetKeyState("Shift", "P"))
        SendEvent "{Blind}{LShift down}"
}

; Modifier chord with explicit down / pause / up steps (what PowerToys needs to see).
; If Notepad is active it is defocused first (Notepad grabs the Alt key).
ChordSend(mods, key, defocus := true) {
    if (defocus && InNotepad()) {
        try WinActivate "ahk_class Shell_TrayWnd"
        Sleep 100
    }
    down := ""
    up := ""
    for m in [["^", "LCtrl"], ["!", "LAlt"], ["#", "LWin"], ["+", "LShift"]] {
        if !InStr(mods, m[1])
            continue
        if (m[1] = "+" && GetKeyState("Shift", "P"))
            continue
        down .= "{" m[2] " down}"
        up := "{" m[2] " up}" up
    }
    SendEvent "{Blind}" down
    Sleep ChordGap
    SendEvent "{Blind}{" key "}"
    Sleep ChordGap
    SendEvent "{Blind}" up
}

HopperKey() => ChordSend("^!#+", "Left")

; ---------- sounds (every sound respects SoundsOn) ----------
PlayWin(name, f := 880, d := 120) {
    if !SoundsOn
        return
    p := A_WinDir "\Media\" name
    if FileExist(p)
        SoundPlay p
    else
        SoundBeep f, d
}

PleasantBeep() => PlayWin("Speech Disambiguation.wav")

; Quiet tones for mode on / off: list = [[freq, ms], ...]
Tones(list, vol := 0) {
    static buf := ""
    if !SoundsOn
        return
    if (vol = 0)
        vol := ModeBeepVol
    rate := 22050
    total := 0
    for t in list
        total += Round(rate * t[2] / 1000)
    dataLen := total * 2
    buf := Buffer(44 + dataLen, 0)
    NumPut("UInt", 0x46464952, buf, 0)
    NumPut("UInt", 36 + dataLen, buf, 4)
    NumPut("UInt", 0x45564157, buf, 8)
    NumPut("UInt", 0x20746D66, buf, 12)
    NumPut("UInt", 16, buf, 16)
    NumPut("UShort", 1, buf, 20)
    NumPut("UShort", 1, buf, 22)
    NumPut("UInt", rate, buf, 24)
    NumPut("UInt", rate * 2, buf, 28)
    NumPut("UShort", 2, buf, 32)
    NumPut("UShort", 16, buf, 34)
    NumPut("UInt", 0x61746164, buf, 36)
    NumPut("UInt", dataLen, buf, 40)
    pos := 44
    for t in list {
        n := Round(rate * t[2] / 1000)
        Loop n {
            i := A_Index - 1
            env := Min(1, i / 200, (n - i) / 200)
            v := Round(32767 * vol * env * Sin(2 * 3.14159265 * t[1] * i / rate))
            NumPut("Short", v, buf, pos)
            pos += 2
        }
    }
    DllCall("winmm\PlaySoundW", "Ptr", buf.Ptr, "Ptr", 0, "UInt", 0x5)
}

ModeOn()  => Tones([[700, 70], [1000, 90]])
ModeOff() => Tones([[1000, 70], [700, 90]])

; ---------- tray icon: draws the ❖ symbol into a 32x32 icon file (color = RRGGBB hex string) ----------
MakeHyperIcon(path, color) {
    sz := 32
    rgb := Integer("0x" color)
    r := (rgb >> 16) & 0xFF
    g := (rgb >> 8) & 0xFF
    b := rgb & 0xFF

    hdc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    bmi := Buffer(40, 0)
    NumPut("UInt", 40, bmi, 0)
    NumPut("Int", sz, bmi, 4)
    NumPut("Int", -sz, bmi, 8)
    NumPut("UShort", 1, bmi, 12)
    NumPut("UShort", 32, bmi, 14)
    bits := 0
    hbm := DllCall("CreateDIBSection", "Ptr", hdc, "Ptr", bmi, "UInt", 0, "Ptr*", &bits, "Ptr", 0, "UInt", 0, "Ptr")
    old := DllCall("SelectObject", "Ptr", hdc, "Ptr", hbm, "Ptr")
    font := DllCall("CreateFontW", "Int", -30, "Int", 0, "Int", 0, "Int", 0, "Int", 700, "UInt", 0, "UInt", 0
        , "UInt", 0, "UInt", 1, "UInt", 0, "UInt", 0, "UInt", 4, "UInt", 0, "Str", "Segoe UI Symbol", "Ptr")
    oldF := DllCall("SelectObject", "Ptr", hdc, "Ptr", font, "Ptr")
    DllCall("SetTextColor", "Ptr", hdc, "UInt", 0xFFFFFF)
    DllCall("SetBkMode", "Ptr", hdc, "Int", 1)
    rc := Buffer(16, 0)
    NumPut("Int", sz, rc, 8)
    NumPut("Int", sz, rc, 12)
    DllCall("DrawTextW", "Ptr", hdc, "Str", Chr(0x2756), "Int", -1, "Ptr", rc, "UInt", 0x25)

    pix := sz * sz * 4
    mask := sz * 4
    dataLen := 40 + pix + mask
    ico := Buffer(22 + dataLen, 0)
    NumPut("UShort", 1, ico, 2)
    NumPut("UShort", 1, ico, 4)
    NumPut("UChar", sz, ico, 6)
    NumPut("UChar", sz, ico, 7)
    NumPut("UShort", 1, ico, 10)
    NumPut("UShort", 32, ico, 12)
    NumPut("UInt", dataLen, ico, 14)
    NumPut("UInt", 22, ico, 18)
    NumPut("UInt", 40, ico, 22)
    NumPut("Int", sz, ico, 26)
    NumPut("Int", sz * 2, ico, 30)
    NumPut("UShort", 1, ico, 34)
    NumPut("UShort", 32, ico, 36)
    Loop sz {
        y := A_Index - 1
        Loop sz {
            x := A_Index - 1
            a := NumGet(bits, (y * sz + x) * 4, "UChar")
            dst := 62 + ((sz - 1 - y) * sz + x) * 4
            NumPut("UInt", (a << 24) | (r << 16) | (g << 8) | b, ico, dst)
        }
    }

    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldF)
    DllCall("SelectObject", "Ptr", hdc, "Ptr", old)
    DllCall("DeleteObject", "Ptr", font)
    DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", hdc)

    try FileDelete path
    f := FileOpen(path, "w")
    f.RawWrite(ico, ico.Size)
    f.Close()
}

; ---------- stuck keys ----------
ReleaseKeys() {
    for k in ["LCtrl", "RCtrl", "LAlt", "RAlt", "LShift", "RShift", "LWin", "RWin"]
        SendEvent "{Blind}{" k " up}"
    for b in ["LButton", "RButton", "MButton", "XButton1", "XButton2"] {
        try {
            if GetKeyState(b) {
                n := (b = "LButton") ? "Left" : (b = "RButton") ? "Right" : (b = "MButton") ? "Middle" : (b = "XButton1") ? "X1" : "X2"
                SendEvent "{Blind}{Click " n " Up}"
            }
        }
    }
    Loop 254 {
        vk := A_Index
        if (vk <= 6 || vk = 0x10 || vk = 0x11 || vk = 0x12 || vk = 0x14 || vk = 0x5B || vk = 0x5C
            || vk = 0x90 || vk = 0x91 || (vk >= 0xA0 && vk <= 0xA5))
            continue
        name := Format("vk{:02X}", vk)
        try {
            if GetKeyState(name)
                SendEvent "{Blind}{" name " up}"
        }
    }
}

UriEncode(str) {
    out := ""
    buf := Buffer(StrPut(str, "UTF-8"))
    StrPut(str, buf, "UTF-8")
    Loop buf.Size - 1 {
        b := NumGet(buf, A_Index - 1, "UChar")
        if (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A) || b = 0x2D || b = 0x2E || b = 0x5F || b = 0x7E
            out .= Chr(b)
        else
            out .= "%" Format("{:02X}", b)
    }
    return out
}

; ---------- clipboard / selection ----------
GetSelection() {
    saved := ClipboardAll()
    A_Clipboard := ""
    SendLifted("^c")
    text := ClipWait(0.6) ? A_Clipboard : ""
    A_Clipboard := saved
    return text
}

CopyText() {
    A_Clipboard := ""
    Sleep 30
    SendLifted("^c")
    return ClipWait(0.5) ? A_Clipboard : ""
}

PasteText(text) {
    saved := ClipboardAll()
    A_Clipboard := text
    ClipWait 1
    SendLifted("^v")
    Sleep PasteDelay
    A_Clipboard := saved
}

; ---------- Word / Outlook (COM) ----------
; Word: the Selection. Outlook (classic): the compose window's Word editor, or the
; inline reply editor in the reading pane. Returns "" if there isn't one.
GetWordSel() {
    try {
        if InWord()
            return ComObjActive("Word.Application").Selection
        if InOutlook() {
            ol := ComObjActive("Outlook.Application")
            try {
                s := ol.ActiveInspector.WordEditor.Application.Selection
                if IsObject(s)
                    return s
            }
            try {
                s := ol.ActiveExplorer.ActiveInlineResponseWordEditor.Application.Selection
                if IsObject(s)
                    return s
            }
        }
    }
    return ""
}

UndoBegin(ws) {
    try {
        ur := ws.Application.UndoRecord
        ur.StartCustomRecord("Hyper edit")
        return ur
    }
    return ""
}

UndoEnd(ur) {
    if IsObject(ur)
        try ur.EndCustomRecord()
}

SelText() {
    ws := GetWordSel()
    if ws {
        try {
            return ws.Text
        }
        return ""
    }
    return GetSelection()
}

ReplaceSel(text) {
    ws := GetWordSel()
    if ws {
        ur := UndoBegin(ws)
        try {
            r := ws.Range
            r.Text := text
            ws.SetRange(r.End, r.End)
        }
        UndoEnd(ur)
        return
    }
    PasteText(text)
}

WrapSel(open, close) {
    ws := GetWordSel()
    if ws {
        ur := UndoBegin(ws)
        try {
            t := ws.Text
            if (t = "") {
                p := ws.Start
                r := ws.Range
                r.InsertAfter(open close)
                ws.SetRange(p + StrLen(open), p + StrLen(open))
            } else {
                RegExMatch(t, "s)^(\s*)(.*?)(\s*)$", &m)
                s := ws.Start
                e := ws.End
                r := ws.Range
                r.SetRange(s + StrLen(m[1]), e - StrLen(m[3]))
                r.InsertAfter(close)
                r.InsertBefore(open)
                ws.SetRange(r.End, r.End)
            }
        }
        UndoEnd(ur)
        return
    }
    S := GetSelection()
    if S = "" {
        TypeText(open close)
        SendLifted("{Left " StrLen(close) "}")
        return
    }
    RegExMatch(S, "s)^(\s*)(.*?)(\s*)$", &m)
    PasteText(m[1] open m[2] close m[3])
}

WordCase(ws, kind) {
    ur := UndoBegin(ws)
    try ws.Range.ChangeCase(kind)
    UndoEnd(ur)
}

; ---------- Excel: keyboard-driven so every change can be undone ----------
XlRibbon(keys*) {
    SendLifted("!" keys[1])
    for i, k in keys {
        if (i = 1)
            continue
        Sleep RibbonDelay
        SendLifted(k)
    }
}

ExcelDeleteRow() {
    SendLifted("+{Space}")
    Sleep 80
    SendLifted("^-")
}

ExcelClearRow() {
    SendLifted("+{Space}")
    Sleep 100
    XlRibbon("h", "e", "a")              ; Home > Clear > Clear All
}

ExcelRowBelow() {
    SendLifted("{Down}")
    Sleep 60
    SendLifted("+{Space}")
    Sleep 60
    SendLifted("^+=")
    Sleep 120
    SendLifted("+{Backspace}")           ; back to just the active cell
}

; ---------- remove brackets / quotes ----------
StripWrappers(t) {
    for c in StrSplit(BracketChars)
        t := StrReplace(t, c)
    return RegExReplace(t, "(^|\s)['\x{2018}]|['\x{2019}](?=\s|$)", "$1")
}

RemoveWrappersKeys() {
    saved := ClipboardAll()
    S := CopyText()
    if S = "" {
        A_Clipboard := saved
        return
    }
    n := StrLen(StrReplace(S, "`r`n", "`n"))
    SendLifted("{Left}")
    SendLifted("+{Left}")
    pre := CopyText()
    hasPre := (StrLen(pre) = 1 && InStr(WrapChars, pre))
    if (pre != "")
        SendLifted(hasPre ? "{Left}" : "{Right}")
    SendLifted("+{Right " (n + (hasPre ? 1 : 0)) "}")
    base := (hasPre ? pre : "") S
    SendLifted("+{Right}")
    T2 := CopyText()
    extended := (StrLen(T2) > StrLen(base))
    last := SubStr(T2, -1)
    hasPost := (extended && last != "" && InStr(WrapChars, last))
    if (extended && !hasPost)
        SendLifted("+{Left}")
    T := hasPost ? T2 : base
    T := StripWrappers(T)
    if T = "" {
        SendLifted("{Delete}")
    } else {
        A_Clipboard := T
        ClipWait 1
        SendLifted("^v")
        Sleep PasteDelay
    }
    A_Clipboard := saved
}

RemoveWrappers() {
    ws := GetWordSel()
    if ws {
        ur := UndoBegin(ws)
        try {
            doc := ws.Document
            s := ws.Start
            e := ws.End
            selT := ws.Text
            pre := ""
            post := ""
            if (s > 0)
                pre := doc.Range(s - 1, s).Text
            if (e + 1 <= doc.Content.End)
                post := doc.Range(e, e + 1).Text
            hasPre := (StrLen(pre) = 1 && InStr(WrapChars, pre)) ? 1 : 0
            hasPost := (StrLen(post) = 1 && InStr(WrapChars, post)) ? 1 : 0
            oldT := (hasPre ? pre : "") selT (hasPost ? post : "")
            newT := StripWrappers(oldT)
            if (newT != oldT) {
                r := doc.Range(s - hasPre, e + hasPost)
                r.Text := newT
                ws.SetRange(r.End, r.End)
            }
        }
        UndoEnd(ur)
        return
    }
    RemoveWrappersKeys()
}

; ---------- misc text helpers ----------
; Removes everything from the first "?" onward.
CleanUrl(url) {
    url := Trim(url)
    p := InStr(url, "?")
    return p ? SubStr(url, 1, p - 1) : url
}

; keepFirst: leave the first word's first letter alone (selection started mid-word).
SmartTitle(s, keepFirst := false) {
    static minor := Map("a",1,"an",1,"the",1,"and",1,"but",1,"or",1,"nor",1,"for",1,"so",1,"yet",1
        ,"as",1,"at",1,"by",1,"in",1,"of",1,"off",1,"on",1,"per",1,"to",1,"up",1,"via",1,"vs",1)
    allUpper := (s == StrUpper(s))
    out := ""
    pos := 1
    sentStart := true
    first := true
    while RegExMatch(s, "[\p{L}\p{N}][\p{L}\p{N}'’]*", &m, pos) {
        gap := SubStr(s, pos, m.Pos - pos)
        if RegExMatch(gap, "[.!?:\r\n]")
            sentStart := true
        out .= gap
        w := m[0]
        lw := StrLower(w)
        if (first && keepFirst)
            w2 := allUpper ? lw : w
        else if (!allUpper && RegExMatch(w, "\p{Ll}\p{Lu}|\p{Lu}\p{Lu}"))
            w2 := w
        else if (!sentStart && minor.Has(lw))
            w2 := lw
        else
            w2 := StrUpper(SubStr(lw, 1, 1)) SubStr(lw, 2)
        first := false
        out .= w2
        sentStart := false
        pos := m.Pos + m.Len
    }
    return out SubStr(s, pos)
}

; Is the character just before the selection a letter? (selection starts mid-word)
PrevCharIsLetter(n) {
    ws := GetWordSel()
    if ws {
        try {
            s := ws.Start
            if (s > 0)
                return RegExMatch(ws.Document.Range(s - 1, s).Text, "^\p{L}$") ? true : false
        }
        return false
    }
    saved := ClipboardAll()
    SendLifted("{Left}")
    SendLifted("+{Left}")
    pre := CopyText()
    if (pre != "")
        SendLifted("{Right}")
    SendLifted("+{Right " n "}")
    A_Clipboard := saved
    return RegExMatch(pre, "^\p{L}$") ? true : false
}

; Copies the selection, opens Find & Replace, pastes it into the Find box
FindReplace() {
    saved := ClipboardAll()
    A_Clipboard := ""
    SendLifted("^c")
    ClipWait 0.6
    SendLifted("^h")
    WinWait "ahk_class #32770", , 2
    Sleep 350
    SendLifted("^v")
    Sleep 100
    SendLifted("{Tab}")
    Sleep 250
    A_Clipboard := saved
}

Hyperlink() {
    url := Trim(A_Clipboard)
    ws := GetWordSel()
    if (ws && url != "") {
        ur := UndoBegin(ws)
        try {
            r := ws.Range
            if (ws.Text = "")
                r.Text := url
            ws.Document.Hyperlinks.Add(r, url)
            ws.SetRange(r.End, r.End)
        }
        UndoEnd(ur)
        return
    }
    SendLifted("^k")
    Sleep 700
    SendLifted("^v")
    Sleep PasteDelay
    SendLifted("{Enter}")
}

; ---------- apps ----------
NewNotepadTab() {
    if WinExist("ahk_exe notepad.exe") {
        WinActivate
        WinWaitActive "ahk_exe notepad.exe", , 2
        Sleep 100
        SendLifted("^n")
        Sleep 200
    } else {
        Run "notepad.exe"
        WinWait "ahk_exe notepad.exe", , 5
        WinActivate
        WinWaitActive "ahk_exe notepad.exe", , 3
        Sleep 300
    }
}

; Opens Save As, climbs to the Desktop with Alt+Up (10 times always ends on the Desktop),
; and leaves the cursor in the file name field.
SaveToDesktop() {
    wasNotepad := InNotepad()
    NoShift()
    Send (wasNotepad ? "^+s" : "{F12}")
    if !WinWaitActive("Save As", , 5)
        return
    Sleep 300
    Loop 10 {
        SendEvent "!{Up}"
        Sleep 130
    }
    Sleep 150
    SendEvent "^a"
}

; ---------- rows / lines ----------
; Excel: insert a row below. Word: add a table row below. Returns true if it did something.
NewRowBelow() {
    if InExcel() {
        ExcelRowBelow()
        return true
    }
    ws := GetWordSel()
    if ws {
        inTable := false
        try inTable := ws.Information(12)
        if inTable {
            ur := UndoBegin(ws)
            try ws.InsertRowsBelow(1)
            UndoEnd(ur)
            return true
        }
    }
    return false
}

; End of line, Enter, -----, Enter (Word / Outlook: a real horizontal line). One undo step.
InsertLine() {
    ws := GetWordSel()
    if ws {
        ur := UndoBegin(ws)
        try {
            ws.EndKey(5)
            ws.TypeParagraph()
            ws.InlineShapes.AddHorizontalLineStandard(ws.Range)
            ws.EndKey(5)
            ws.TypeParagraph()
        }
        UndoEnd(ur)
        return
    }
    NoShift()
    SendLifted("{End}")
    PasteText("`r`n-----`r`n")
}

; ---------- speech / text grab ----------
GetVoice() {
    global Voice
    if !IsObject(Voice)
        Voice := ComObject("SAPI.SpVoice")
    return Voice
}

IsSpeaking() {
    try {
        return IsObject(Voice) && Voice.Status.RunningState = 2
    }
    return false
}

StopSpeech() {
    try GetVoice().Speak("", 3)
}

GrabText() {
    saved := ClipboardAll()
    A_Clipboard := ""
    NoShift()
    Send "#+t"
    ToolTip "Select the area to read  (Esc to cancel)", 20, 20, 6
    ok := false
    Loop 1200 {
        if GetKeyState("Escape", "P")
            break
        if GetKeyState("LButton", "P") {
            ok := true
            break
        }
        Sleep 25
    }
    if ok {
        while GetKeyState("LButton", "P") {
            if GetKeyState("Escape", "P") {
                ok := false
                break
            }
            Sleep 25
        }
    }
    ToolTip "", , , 6
    text := ""
    if (ok && ClipWait(4))
        text := Trim(A_Clipboard)
    if (text = "")
        A_Clipboard := saved
    return text
}

ReadAloud() {
    if IsSpeaking() {
        StopSpeech()
        return
    }
    text := Trim(GetSelection())
    if (text = "") {
        text := GrabText()
        if (text = "")
            return
    }
    GetVoice().Speak(text, 1)
}