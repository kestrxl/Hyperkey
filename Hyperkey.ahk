#Requires AutoHotkey v2.0
#SingleInstance Force
#Include %A_ScriptDir%\Lib\symbol_script.ahk
#Include %A_ScriptDir%\Lib\Hyperkey_lib.ahk
#Include %A_ScriptDir%\Lib\window_script.ahk
#Include %A_ScriptDir%\Lib\modes_script.ahk
#Include %A_ScriptDir%\Lib\macro_script.ahk
#Include %A_ScriptDir%\Lib\date_script.ahk
#Include %A_ScriptDir%\Lib\heading_script.ahk
#Include %A_ScriptDir%\Lib\help_script.ahk
#Include %A_ScriptDir%\Lib\system_script.ahk
#Include %A_ScriptDir%\Lib\office_script.ahk
#Include %A_ScriptDir%\Lib\gesture_script.ahk
#Include %A_ScriptDir%\Lib\addendum_script.ahk
; the next line is a generated list of the addendum files (see Lib\Addendum\INSTRUCTIONS.txt)
#Include %A_ScriptDir%\Lib\Addendum\_index.ahk

SendMode "Event"
SetTitleMatchMode 2
SetWorkingDir A_ScriptDir
CoordMode "Mouse", "Screen"
CoordMode "ToolTip", "Screen"

; ============================================================
; ◇ = Meta  = Caps Lock held            ❖ = Hyper = Caps Lock held + Shift
; () = no modifier, (^) (!) (#) (+) = Ctrl / Alt / Win / Shift
; Every key is switched on by its line in Hyperkey_config.txt (comment it out with ; to switch it off).
; Everything is off while IgnoreExe (TeamViewer) is the active window.
; ============================================================

CfgS := Map()
CfgK := Map()
CfgD := Map()
CfgList := []
LoadConfig()
HPAddSpare()                      ; spare keys for the help popup (Lib\help_script.ahk)
AddendumLoad()                    ; Lib\Addendum: one code file per key (may reload once if the folder changed)

SetKeyDelay CfgNum("KeyDelay", 15), CfgNum("KeyPress", 15)
SetMouseDelay CfgNum("MouseDelay", 10)
A_MaxHotkeysPerInterval := CfgNum("MaxHotkeysPerInterval", 400)

BracketChars := "()[]{}<>`"" Chr(0x201C) Chr(0x201D) Chr(0xAB) Chr(0xBB)
WrapChars := BracketChars "'" Chr(0x2018) Chr(0x2019)

IgnoreExe          := CfgStr("IgnoreExe", "TeamViewer.exe")
SoundsOn           := (StrLower(CfgStr("Sounds", "on")) != "off")
ModeBeepVol        := CfgNum("ModeBeepVol", 0.3)
GestureDist        := CfgNum("GestureDist", 300)
SmallGestureMin    := CfgNum("SmallGestureMin", 50)
SmallGestureMax    := CfgNum("SmallGestureMax", 250)
TabScrollDelay     := CfgNum("TabScrollDelay", 200)
TabWheelApps       := StrReplace(CfgStr("TabWheelApps", "chrome.exe,msedge.exe,firefox.exe,EXCEL.EXE,notepad.exe,explorer.exe"), " ")
CtrlDoubleTap      := CfgNum("CtrlDoubleTap", 300)
ChordGap           := CfgNum("ChordGap", 40)
ClickGap           := CfgNum("ClickGap", 80)
PasteDelay         := CfgNum("PasteDelay", 250)
RibbonDelay        := CfgNum("RibbonDelay", 150)
MacroPlayGap       := CfgNum("MacroPlayGap", 40)
MacroRepeatGap     := CfgNum("MacroRepeatGap", 80)
TimestampFmt       := CfgStr("TimestampFmt", "yy/MM/dd ddd h:mmtt")
TimestampSuffix    := CfgStr("TimestampSuffix", ":")
DateFmt            := CfgStr("DateFmt", "yyyy/MM/dd")
QuickFolder        := CfgStr("QuickFolder", "")
TrackerFile        := CfgStr("TrackerFile", "")
PowerToysExe       := CfgStr("PowerToysExe", "")
AwakeHours         := CfgNum("AwakeHours", 0)
InvertQuotes       := (StrLower(CfgStr("InvertQuotes", "on")) != "off")
MacroFile          := ScriptPath(CfgStr("MacroFile", "Lib\quickmacro.txt"))

; ---------- state ----------
Meta := false
CapsReal := false
Disabled := false
Recording := false
Playing := false
MacroEvents := []
MacroHeld := Map()
RecHook := ""
Voice := ""
LastTabTick := 0
CtrlSticky := false
CtrlDownTick := 0
CtrlLastTap := 0
CtrlSide := ""
X1Mode := ""
PasteMode := false
PasteStep := 1
MacroMode := false
FormatMode := false          ; unused now; EscAll in modes_script still reads these three
RepeatMode := false
RepeatPending := false
Awake := false
AwakeBar := ""

LoadMacro()
SetCapsLockState "AlwaysOff"
RegisterStubs()
SetHyperIcon(false)
SetTimer Tick, 25

; ============================================================
; CONTEXT HELPERS
; ============================================================
NotTV()       => !WinActive("ahk_exe " IgnoreExe)
Active()      => (!Disabled && NotTV())
MetaOn()      => (Meta && Active())
Free()        => (!Meta && Active())
AnyMode()     => (PasteMode || MacroMode || Playing || IsSpeaking())
AnyMouseBtn() => (GetKeyState("LButton", "P") || GetKeyState("RButton", "P") || GetKeyState("MButton", "P")
    || GetKeyState("XButton1", "P") || GetKeyState("XButton2", "P"))

; Hotkey name -> config key name
TokName(hk) {
    k := StrLower(RegExReplace(hk, "^[~*$<>^!+#]+"))
    if (k = "wheelup" || k = "wheeldown")
        return "wheel"
    if (k = "sc029")
        return "``"
    return CfgNorm(k)
}

; Config key name -> AutoHotkey key name ("" = not a real key, no stub)
TokToAhk(t) {
    static skip := Map("lb", 1, "rb", 1, "mb", 1, "wheel", 1, "m4", 1, "m5", 1, "moveup", 1, "movedown", 1, "moveleft", 1, "moveright", 1, "flickup", 1, "flickdown", 1, "flickleft", 1, "flickright", 1
        , "caps", 1, "shifts", 1, "ctrl", 1)
    static tbl := Map("esc", "Escape", "``", "SC029", "pgup", "PgUp", "pgdn", "PgDn", "scrolllock", "ScrollLock"
        , "printscreen", "PrintScreen", "enter", "Enter", "space", "Space", "tab", "Tab", "backspace", "Backspace"
        , "delete", "Delete", "insert", "Insert", "home", "Home", "end", "End", "up", "Up", "down", "Down"
        , "left", "Left", "right", "Right")
    if skip.Has(t)
        return ""
    return tbl.Has(t) ? tbl[t] : t
}

; A key that has an addendum file is skipped by MCtx / HCtx (so the original code stands aside) and handled by AMCtx / AHCtx
MCtx(hk) => (MetaOn() && !ShiftOn() && CfgK.Has(TokName(hk) "|m") && !AddMap.Has(TokName(hk) "|m"))
HCtx(hk) => (MetaOn() && ShiftOn() && CfgK.Has(TokName(hk) "|h") && !AddMap.Has(TokName(hk) "|h"))
AMCtx(hk) => (MetaOn() && !ShiftOn() && CfgK.Has(TokName(hk) "|m") && AddMap.Has(TokName(hk) "|m"))
AHCtx(hk) => (MetaOn() && ShiftOn() && CfgK.Has(TokName(hk) "|h") && AddMap.Has(TokName(hk) "|h"))
NCtx(hk) => (Free() && CfgK.Has(TokName(hk) "|n"))

; Mouse button 4: plain = play/pause | ◇ = repeat. Mode is fixed on press, action on release.
X1Ctx(hk) {
    if InStr(hk, " up")
        return (X1Mode != "")
    mode := Meta ? (ShiftOn() ? "h" : "m") : "n"
    return (Active() && CfgK.Has("m4|" mode))
}

; Every ◇ / ❖ config line gets a "send the chord" stub (Ctrl+Alt+Win[+Shift]+key). Whether it fires is
; checked on each press, so switching a key on in the help window works straight away.
; Keys with their own code below take priority.
RegisterStubs() {
    done := Map()
    for k, fn in AddMap {                ; keys with an addendum file run that code instead of sending the chord
        p := StrSplit(k, "|")
        key := TokToAhk(p[1])
        if (key = "")
            continue
        done[key "|" p[2]] := 1
        try {
            HotIf (p[2] = "h" ? AHCtx : AMCtx)
            Hotkey "*" key, AddRun.Bind(fn), "On"
        }
    }
    for e in CfgList {
        if (e.mod != "m" && e.mod != "h")
            continue
        key := TokToAhk(e.key)
        if (key = "" || done.Has(key "|" e.mod))
            continue
        done[key "|" e.mod] := 1
        isH := (e.mod = "h")
        try {
            HotIf (isH ? HCtx : MCtx)
            Hotkey "*" key, StubChord.Bind(isH ? "^!#+" : "^!#", key), "On"
        }
    }
    HotIf
}

StubChord(mods, key, *) {
    ChordSend(mods, key)
}

MouseOnTaskbar() {
    MouseGetPos(, , &h)
    try {
        c := WinGetClass(h)
        return (c = "Shell_TrayWnd" || c = "Shell_SecondaryTrayWnd")
    }
    return false
}

ReleaseSticky() {
    global CtrlSticky
    if !CtrlSticky
        return
    CtrlSticky := false
    SendEvent "{Blind}{LCtrl up}{RCtrl up}"
}

ReleaseAllKeys() {
    global CtrlSticky, Meta
    CtrlSticky := false
    Meta := false
    ReleaseKeys()
}

CtrlPress() {
    global CtrlDownTick
    if CtrlSticky
        ReleaseSticky()
    if !CtrlDownTick
        CtrlDownTick := A_TickCount
}

CtrlRelease(key) {
    global CtrlDownTick, CtrlLastTap, CtrlSticky, CtrlSide
    clean := (CtrlDownTick && A_PriorKey = key && A_TickCount - CtrlDownTick < CtrlDoubleTap)
    CtrlDownTick := 0
    if !clean {
        CtrlLastTap := 0
        return
    }
    if (A_TickCount - CtrlLastTap < CtrlDoubleTap && CtrlSide = key) {
        CtrlLastTap := 0
        CtrlSticky := true
        SendEvent "{Blind}{" (key = "RControl" ? "RCtrl" : "LCtrl") " down}"
        PlayWin("Windows Information Bar.wav", 1200, 80)
    } else {
        CtrlLastTap := A_TickCount
        CtrlSide := key
    }
}

ToggleCaps() {
    global CapsReal
    CapsReal := !CapsReal
    SetCapsLockState CapsReal ? "AlwaysOn" : "AlwaysOff"
    ToolTip "Caps Lock " (CapsReal ? "ON" : "off"), , , 10
    SetTimer () => ToolTip("", , , 10), -700
}

; ◇U in a browser: copy the page URL, cleaned
CopyBrowserUrl() {
    saved := ClipboardAll()
    A_Clipboard := ""
    SendLifted("^l")
    Sleep 150
    SendLifted("^c")
    if ClipWait(0.7) {
        SendLifted("{Escape}{Escape}")
        A_Clipboard := CleanUrl(A_Clipboard)
        HkTip("URL copied", 900)
    } else {
        A_Clipboard := saved
    }
}

ArrowKey(dir) {
    if InBrowser() {
        if (dir = "Up")
            Send "^t"
        else if (dir = "Down")
            Send "^w"
        else if (dir = "Left")
            Send "^{PgUp}"
        else
            Send "^{PgDn}"
    } else if InExcel() {
        if (dir = "Up")
            ExcelSheetJump(false)
        else if (dir = "Down")
            ExcelSheetJump(true)
        else if (dir = "Left")
            Send "^{PgUp}"
        else
            Send "^{PgDn}"
    } else if (InWord() || InOutlook() || InNotepad()) {
        if (dir = "Up")
            Send "^{Home}"
        else if (dir = "Down")
            Send "^{End}"
        else if (dir = "Left")
            Send "{Home}"
        else
            Send "{End}"
    }
}

; ◇PgDn: play the macro once; keep holding PgDn to repeat
PlayMacroHeld() {
    if MacroMode {
        ToggleMacroMode()
        return
    }
    if !MacroEvents.Length {
        NoMacroTip()
        return
    }
    PlayOnce()
    if !KeyWait("PgDn", "T0.3") {
        while GetKeyState("PgDn", "P") {
            PlayOnce()
            Sleep MacroRepeatGap
        }
    }
    SendEvent "{Blind}{LCtrl up}{LAlt up}{LShift up}{LWin up}"
}

; ---------- macro pad ----------
OpenTracker() {
    if WinExist("Training Tracker") {
        WinActivate
        return
    }
    if (TrackerFile = "") {
        HkTip("Set TrackerFile in the config", 2000)
        return
    }
    try Run '"' TrackerFile '"'
}

; ◇F12: flip between desktop 1 and 2
ToggleDesktop() {
    cur := CurrentDesktop(&cnt)
    GoDesktop(cur = 1 ? 2 : 1)
}

InsertLineKey() {
    if InExcel()
        return
    InsertLine()
}

; ============================================================
; CAPS LOCK ITSELF (deliberately not tied to a #HotIf condition)
; ============================================================
#HotIf
*CapsLock:: {
    global Meta
    if !NotTV()
        return
    if !KeyOn("caps|n") {
        ToggleCaps()
        KeyWait "CapsLock"
        return
    }
    Meta := true
}

*CapsLock up:: {
    global Meta
    Meta := false
}

; ◇End: all on / off (works while switched off, too)
#HotIf Meta && !ShiftOn() && NotTV() && KeyOn("end|m")
*End:: ToggleAll()

; ============================================================
; NORMAL ()  -  plain keys and standard modifier keys
; ============================================================
#HotIf NotTV() && KeyOn("shifts|n")
~LShift & RShift:: ToggleCaps()
~RShift & LShift:: ToggleCaps()

; Double-tap either Ctrl = hold it until the next mouse button is released
#HotIf Active() && KeyOn("ctrl|n")
~LCtrl::    CtrlPress()
~RCtrl::    CtrlPress()
~LCtrl up:: CtrlRelease("LControl")
~RCtrl up:: CtrlRelease("RControl")

#HotIf CtrlSticky && Active()
*Escape:: {
    ReleaseSticky()
    HkTip("Ctrl released", 700)
}

#HotIf Active() && KeyOn("pgup|^")
^PgUp:: {
    ReleaseAllKeys()
    PlayWin("Speech Off.wav", 660, 90)
}

; Ctrl+H: with text selected (Word, Notepad) open Find & Replace with it already in the Find box
#HotIf Active() && KeyOn("h|^") && (InWord() || InNotepad())
$^h:: {
    if (SelText() = "")
        Send "^h"
    else
        FindReplace()
}

; Ctrl+K: when the clipboard is a URL, hyperlink the selection to it
#HotIf Active() && KeyOn("k|^") && (InWord() || InOutlook() || InExcel() || InPpt() || InTeams())
$^k:: {
    if RegExMatch(Trim(A_Clipboard), "i)^(https?://|www\.)\S+$")
        Hyperlink()
    else
        Send "^k"
}

; Shift+Enter in Excel = line break in cell
#HotIf Free() && KeyOn("enter|+") && InExcel()
+Enter:: SendLifted("!{Enter}")

#HotIf NCtx(ThisHotkey)
Insert::     return                      ; blocked
ScrollLock:: Send "#h"                   ; dictation
XButton2::   Send "{F22}"                ; radial menu placeholder

; Button 4: mode fixed on press, action on release. plain = play/pause | ◇ = repeat (Ctrl+Y)
#HotIf X1Ctx(ThisHotkey)
*XButton1:: {
    global X1Mode
    X1Mode := Meta ? "repeat" : "play"
}

*XButton1 up:: {
    global X1Mode
    m := X1Mode
    X1Mode := ""
    if (m = "play")
        Send "{Media_Play_Pause}"
    else if (m = "repeat")
        SendLifted("^y")
}

#HotIf Free() && KeyOn("wheel|+")
+WheelUp::   Send "{WheelLeft}"
+WheelDown:: Send "{WheelRight}"

#HotIf Free() && KeyOn("wheel|n") && MouseOnTaskbar()
WheelUp::   Send "{Volume_Up}"
WheelDown:: Send "{Volume_Down}"

; ============================================================
; MODES (copy/paste, macro)
; ============================================================
#HotIf PasteMode && MetaOn()
*LButton:: PasteModeClick()

#HotIf PasteMode && Free()
~RButton:: PasteOff()

#HotIf MacroMode && Free()
PgDn:: MacroTap()

#HotIf Free() && AnyMode()
~Escape:: EscAll()

#HotIf Recording && Free()
~*LButton:: MacroEvents.Push("CLICK:L")
~*RButton:: MacroEvents.Push("CLICK:R")
~*MButton:: MacroEvents.Push("CLICK:M")

; ============================================================
; ◇ META = Caps Lock held
; ============================================================
#HotIf MCtx(ThisHotkey)

; ---------------- LETTERS ----------------
*a:: ToggleAwake()
*c:: DoCopyLine()                        ; click, select line, copy
*d:: ShowDatePicker()
*e:: Run 'explorer.exe "' QuickFolder '"'

*f:: {                                   ; next [field] (Word / Outlook)
    if !(InWord() || InOutlook())
        return
    ws := GetWordSel()
    if !ws
        return
    try {
        ws.Find.ClearFormatting()
        ws.Find.Execute("\[*\]", false, false, true, false, false, true, 1)
    }
}

*g:: {
    text := Trim(GetSelection())
    if text = ""
        return
    Run "https://www.google.com/search?q=" UriEncode(text)
}

*j:: {                                   ; join: remove line breaks
    text := SelText()
    if text = ""
        return
    ReplaceSel(Trim(RegExReplace(text, "\s*[\r\n]+\s*", " ")))
}

*k:: {                                   ; hyperlink the whole line to the clipboard URL
    ws := GetWordSel()
    if ws {
        try {
            ws.HomeKey(5, 0)
            ws.EndKey(5, 1)
        }
    } else {
        SendLifted("{Home}+{End}")
    }
    Sleep 150
    Hyperlink()
}

*m:: RestoreAllMinimized()
*n:: NewNotepadTab()
*o:: ChordSend("^!#", "o", false)        ; PowerToys Crop and Lock
*p:: ChordSend("#^+", "p", false)        ; PowerToys Always on Top
*r:: ReadAloud()

*s:: {
    if (InWord() || InExcel() || InNotepad())
        SaveToDesktop()
}

*t:: ReplaceSel(FormatTime(, TimestampFmt) TimestampSuffix)

*u:: {                                   ; browser: copy cleaned URL | elsewhere: clean the clipboard URL
    if InBrowser() {
        CopyBrowserUrl()
        return
    }
    A_Clipboard := CleanUrl(A_Clipboard)
    HkTip("URL cleaned", 900)
}

*v:: DoClickPaste()

*x:: {
    A_Clipboard := A_Clipboard
    HkTip("Clipboard is now plain text", 1000)
}

; ---------------- SYMBOLS ----------------
*-:: {                                   ; no caps
    ws := GetWordSel()
    if ws {
        WordCase(ws, 0)
        return
    }
    S := GetSelection()
    if S != ""
        PasteText(StrLower(S))
}

*=:: {                                   ; Title Case
    S := SelText()
    if S = ""
        return
    keep := PrevCharIsLetter(StrLen(StrReplace(S, "`r`n", "`n")))
    ReplaceSel(SmartTitle(S, keep))
}

*[:: WrapSel("[", "]")
*]:: DeleteColumn()

*':: {                                   ; quotes: ◇ = "double" (InvertQuotes = off swaps them)
    if InvertQuotes
        WrapSel('"', '"')
    else
        WrapSel("'", "'")
}

*.:: RemoveWrappers()

*\:: {                                   ; select line (Excel: row)
    if InExcel()
        SendLifted("+{Space}")
    else
        SendLifted("{Home}+{End}")
}

*/:: HelpPopup()
*SC029:: SendLifted("^\")                ; Textblaze dashboard
*8:: TypeText(Chr(0x25C7))               ; types ◇

*0:: {                                   ; clear formatting
    ws := GetWordSel()
    if ws {
        try ws.ClearFormatting()
        return
    }
    if InExcel() {
        XlRibbon("h", "e", "f")
        return
    }
    if InPpt() {
        NoShift()
        Send "^{Space}"
    }
}

; ---------------- SPECIAL ----------------
*Enter::       InsertLineKey()           ; horizontal line
*Insert::      SPShow()                  ; symbol picker
*Escape::      SendLifted("!{F4}")       ; close window
*Space::       ChordSend("^!#", "Space") ; Fluent Search
*Tab::         ChordSend("^!", "Tab")    ; task switcher
*PrintScreen:: Send "#+t"                ; OCR text (Text Extractor)
*ScrollLock::  ReadAloud()
*PgUp::        ToggleRecord()
*PgDn::        PlayMacroHeld()

*Backspace:: {                           ; delete whole line (Excel: delete row)
    if InExcel() {
        ExcelDeleteRow()
        return
    }
    ws := GetWordSel()
    if ws {
        inT := false
        try inT := ws.Information(12)
        if inT {
            SendLifted("{Home}+{End}{Delete}")
            return
        }
    }
    SendLifted("{Home}+{Down}{Delete}")
}

*Delete:: {                              ; Word: delete table row | Excel: clear contents + formats of the selected cells
    if InExcel() {
        XlRibbon("h", "e", "a")
        return
    }
    ws := GetWordSel()
    if ws {
        ur := UndoBegin(ws)
        try ws.Rows.Delete()
        UndoEnd(ur)
    }
}

; ---------------- ARROWS ----------------
*Up::    ArrowKey("Up")
*Down::  ArrowKey("Down")
*Left::  ArrowKey("Left")
*Right:: ArrowKey("Right")

; ---------------- MACRO PAD ----------------
*F9::  MacroKey(1)                       ; circle: open / minimize Notepad
*F10:: OpenTracker()                     ; triangle: Training Tracker
*F11:: OutlookToggle()                   ; square: Outlook, flip Mail / Calendar
*F12:: ToggleDesktop()                   ; X: desktop 1 <-> 2

; ---------------- MOUSE ----------------
*LButton:: {                             ; maximize / restore the window under the cursor
    MouseGetPos(, , &h)
    if (!h || IsShellWin(h))
        return
    if (WinGetMinMax(h) = 1)
        WinRestore h
    else
        WinMaximize h
}

; Right = the contextual button: Explorer / desktop: Shift+right-click | browser: back | Teams: reply with quote | else Undo
*RButton:: {
    MouseGetPos(, , &h)
    if IsExplorerWin(h) {
        SendEvent "{Blind}{LShift down}"
        Sleep 20
        Click "Right"
        Sleep 20
        SendEvent "{Blind}{LShift up}"
    } else if InBrowser() {
        SendLifted("!{Left}")
    } else if InTeams() {
        PlainClick("Right")
        Sleep 250
        SendLifted("q")
    } else {
        SendLifted("^z")
    }
}

*MButton::   HopperKey()
*WheelUp::   TabWheel(-1)
*WheelDown:: TabWheel(1)
*XButton2::  Send "{F23}"

; Flicks (Tick): ◇ + move 300 px = up maximize, down minimize, left / right snap
;   Browser: move 50-250 px then RELEASE Caps = up top, down next heading, left back, right forward

; ============================================================
; ❖ HYPER = Caps Lock held + Shift
; ============================================================
#HotIf HCtx(ThisHotkey)

*c:: DoCopyPara()                        ; click, select paragraph, copy
*m:: ToggleSounds()
*n:: OpenInNotepad()
*r:: RunInNotepad()                      ; Notepad: save, then run with the default program
*v:: TogglePasteMode()

*-:: {                                   ; spaces to underscores
    S := SelText()
    if S = ""
        return
    ReplaceSel(StrReplace(S, " ", "_"))
}

*=:: {                                   ; ALL CAPS
    ws := GetWordSel()
    if ws {
        WordCase(ws, 1)
        return
    }
    S := GetSelection()
    if S != ""
        PasteText(StrUpper(S))
}

*[:: WrapSel("{", "}")

*':: {                                   ; quotes: ❖ = 'single' (InvertQuotes = off swaps them)
    if InvertQuotes
        WrapSel("'", "'")
    else
        WrapSel('"', '"')
}

*,:: WrapSel("<", ">")
*9:: WrapSel("(", ")")
*\:: AddColumnRight()
*8:: TypeText(Chr(0x2756))               ; types ❖

*;:: {                                   ; colon after the line
    SendLifted("{End}")
    TypeText(":")
}

*Enter::       NewRowBelow()             ; new row below (Excel / Word table)
*Space::       ChordSend("^!+", "Space", false)   ; Fluent labels
*Escape::      RestartShell()
*ScrollLock::  ReadAloud()
*PgDn::        ToggleMacroMode()
*Left::        ChordSend("^!#+", "Left")  ; previous window of the app
*Right::       ChordSend("^!#+", "Right")

*Backspace:: {                           ; Excel: delete cells, shift left | elsewhere: delete to start of line
    if InExcel() {
        ExcelDeleteLeft()
        return
    }
    SendLifted("+{Home}{Delete}")
}

*Delete:: {                              ; Word: delete to end of line | Excel: clear the entire row
    if InExcel() {
        ExcelClearRow()
        return
    }
    ws := GetWordSel()
    if ws {
        ur := UndoBegin(ws)
        try {
            ws.EndKey(5, 1)
            if (ws.Text != "")
                ws.Delete()
        }
        UndoEnd(ur)
        return
    }
    SendLifted("+{End}{Delete}")
}

*MButton:: {                             ; close the window under the cursor
    MouseGetPos(, , &h)
    if (h && !IsShellWin(h))
        WinClose h
}

*WheelUp::   SendLifted("#^{Left}")      ; previous / next virtual desktop
*WheelDown:: SendLifted("#^{Right}")
*XButton2::  SendLifted("{F24}")

#HotIf
