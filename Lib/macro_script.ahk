; ============================================================
; macro_script.ahk  -  quick macro recorder / player / macro mode
; #Included by Hyperkey.ahk. Functions only (state variables live in Hyperkey.ahk).
; Keys: Meta+PgUp record/stop | Meta+PgDn play | Hyper+PgDn macro mode
; File: MacroFile (config), relative to the script folder unless a full path is given.
; ============================================================

LoadMacro() {
    global MacroEvents
    if !FileExist(MacroFile)
        return
    try {
        for line in StrSplit(FileRead(MacroFile), "`n", "`r") {
            if line != ""
                MacroEvents.Push(line)
        }
    }
}

SaveMacro() {
    f := ""
    for ev in MacroEvents
        f .= ev "`n"
    SplitPath MacroFile, , &dir
    try DirCreate dir
    try FileDelete MacroFile
    FileAppend f, MacroFile, "UTF-8"
}

ToggleRecord() {
    global Recording, RecHook, MacroEvents, MacroHeld
    if !Recording {
        MacroEvents := []
        MacroHeld := Map()
        RecHook := InputHook("V I")
        RecHook.KeyOpt("{All}", "N")
        RecHook.OnKeyDown := RecKeyDown
        RecHook.OnKeyUp := RecKeyUp
        RecHook.Start()
        Recording := true
        ToolTip "● RECORDING  -  Meta+PgUp to stop", 20, 20, 5
    } else {
        RecHook.Stop()
        Recording := false
        while MacroEvents.Length && RegExMatch(MacroEvents[MacroEvents.Length], "i)^\{(PgUp|CapsLock|(L|R)?Shift) down\}$")
            MacroEvents.Pop()
        SaveMacro()
        ReleaseAllKeys()
        ToolTip "Macro saved: " MacroEvents.Length " steps  (Meta+PgDn plays, Hyper+PgDn = macro mode)", 20, 20, 5
        SetTimer () => ToolTip("", , , 5), -2000
    }
}

RecKeyDown(ih, vk, sc) {
    global MacroEvents, MacroHeld
    name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
    if (name = "" || name = "CapsLock" || MacroHeld.Has(name))
        return
    MacroHeld[name] := true
    MacroEvents.Push("{" name " down}")
}

RecKeyUp(ih, vk, sc) {
    global MacroEvents, MacroHeld
    name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
    if (name = "" || !MacroHeld.Has(name))
        return
    MacroHeld.Delete(name)
    MacroEvents.Push("{" name " up}")
}

PlayOnce() {
    global Playing
    Playing := true
    for ev in MacroEvents {
        if !Playing
            break
        if (SubStr(ev, 1, 6) = "CLICK:") {
            b := SubStr(ev, 7, 1)
            Click (b = "R" ? "Right" : b = "M" ? "Middle" : "Left")
        } else {
            SendEvent ev
        }
        Sleep MacroPlayGap
    }
    Playing := false
}

NoMacroTip() {
    ToolTip "No macro recorded yet", 20, 20, 5
    SetTimer () => ToolTip("", , , 5), -1500
}

; Meta + PgDn: play once
PlayMacro() {
    if !MacroEvents.Length {
        NoMacroTip()
        return
    }
    ToolTip "Playing macro  (Esc to stop)", 20, 20, 5
    PlayOnce()
    ToolTip "", , , 5
    ReleaseAllKeys()
}

; Macro mode (Hyper + PgDn): each PgDn tap plays the macro once; holding PgDn repeats it.
ToggleMacroMode() {
    global MacroMode
    if MacroMode {
        MacroMode := false
        ModeOff()
        ToolTip "", , , 11
        return
    }
    if !MacroEvents.Length {
        NoMacroTip()
        return
    }
    MacroMode := true
    ModeOn()
    ToolTip "Macro mode - tap PgDn to run the macro, hold to repeat  (Esc or Meta+PgDn ends)", 20, 60, 11
}

MacroTap() {
    PlayOnce()
    while (MacroMode && GetKeyState("PgDn", "P")) {
        Sleep MacroRepeatGap
        if (MacroMode && GetKeyState("PgDn", "P"))
            PlayOnce()
    }
    SendEvent "{Blind}{LCtrl up}{LAlt up}{LShift up}{LWin up}"
}