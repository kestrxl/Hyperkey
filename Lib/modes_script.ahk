; ============================================================
; modes_script.ahk  -  copy/paste mode, repeat mode, format mode, Esc
; #Included by Hyperkey.ahk. Functions only (the mode state variables live in Hyperkey.ahk).
; ============================================================

; ---------- click / copy helpers ----------
DoCopyLine() {
    PlainClick()
    Sleep ClickGap
    SendEvent "{Home}+{End}"
    Sleep ClickGap
    SendEvent "^c"
}

DoCopyPara() {
    PlainClick("Left", 3)
    Sleep 100
    SendLifted("^c")
}

DoClickPaste() {
    PlainClick()
    Sleep 100
    SendLifted("^v")
}

; ---------- copy / paste mode (Hyper+V) ----------
TogglePasteMode() {
    global PasteMode, PasteStep
    PasteMode := !PasteMode
    PasteStep := 1
    if PasteMode {
        ModeOn()
        ShowPasteTip()
    } else {
        ModeOff()
        ToolTip "", , , 11
    }
}

PasteOff() {
    global PasteMode
    if !PasteMode
        return
    PasteMode := false
    ModeOff()
    ToolTip "", , , 11
}

ShowPasteTip() {
    ToolTip "Copy/paste mode - next Meta+click: " (PasteStep = 1 ? "COPY line (Hyper+click = paragraph)" : "PASTE") "   (Esc or right click ends)", 20, 60, 11
}

PasteModeClick() {
    global PasteStep
    if (PasteStep = 1) {
        if ShiftOn()
            DoCopyPara()
        else
            DoCopyLine()
        PasteStep := 2
    } else {
        DoClickPaste()
        PasteStep := 1
    }
    ShowPasteTip()
}

; ---------- repeat mode (Hyper+Y): Meta+click / drag acts normally, Ctrl+Y when Caps is released ----------
ToggleRepeatMode() {
    global RepeatMode, RepeatPending
    RepeatMode := !RepeatMode
    RepeatPending := false
    if RepeatMode {
        ModeOn()
        ToolTip "Repeat mode - Meta+click / drag acts normally, Ctrl+Y on Caps release  (Hyper+Y or Esc ends)", 20, 60, 11
    } else {
        ModeOff()
        ToolTip "", , , 11
    }
}

; ---------- format mode (Hyper+F): copy the format once, paste it after each selection until Esc ----------
FormatCopy() {
    if InExcel()
        SendLifted("^c")
    else
        SendLifted("^+c")
}

FormatPaste() {
    if InExcel() {
        SendLifted("^!v")
        Sleep 350
        SendLifted("!t")
        Sleep 100
        SendLifted("{Enter}")
    } else {
        SendLifted("^+v")
    }
}

FormatModeKey() {
    global FormatMode
    if !FormatMode {
        FormatCopy()
        FormatMode := true
        ModeOn()
        ToolTip "Format mode - select text / cells to paste the copied format  (Hyper+F pastes now, Esc ends)", 20, 60, 11
    } else {
        FormatPaste()
    }
}

; Esc ends every mode, stops macro playback and speech.
EscAll() {
    global PasteMode, FormatMode, RepeatMode, MacroMode, Playing, RepeatPending
    wasAny := (PasteMode || FormatMode || RepeatMode || MacroMode)
    PasteMode := false
    FormatMode := false
    RepeatMode := false
    MacroMode := false
    RepeatPending := false
    Playing := false
    if IsSpeaking()
        StopSpeech()
    ToolTip "", , , 11
    ToolTip "", , , 5
    if wasAny
        ModeOff()
}