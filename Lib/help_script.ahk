; ============================================================
; help_script.ahk  -  the ◇/ help popup, built from Hyperkey_config.txt (CfgList)
; #Included by Hyperkey.ahk. HelpPopup() opens / closes it. HPAddSpare() runs once after LoadConfig().
; Zones (keyboard): 0 search, 1 function/key switch, 2 category buttons, 3 list, 4 bottom buttons
; ============================================================
global HP := {gui: "", hl: "", edit: "", lv: "", status: "", intro: "", lab: [], seg: [], bot: []
    , fBtns: [], kBtns: [], fNames: [], kNames: [], vis: [], bw: Map(), pc: Map()
    , rows: [], mode: "func", cat: "Start", zone: 0, catFocus: 1, botFocus: 1
    , modify: false, dirty: false, suppress: false, quiet: false, lvTop: 124, lvBottom: 554
    , subs: ["text", "tables", "navigation", "copy / paste", "excel"]}

; ---------- spare keys: every ◇ / ❖ key that has no config line yet (they just send their chord) ----------
HPAddSpare() {
    static done := false
    if done
        return
    done := true
    have := Map()
    for e in CfgList
        have[e.key "|" e.mod] := true
    keys := []
    Loop 26
        keys.Push(Chr(96 + A_Index))
    Loop 10
        keys.Push(String(Mod(A_Index, 10)))
    for k in ["-", "=", "[", "]", ";", "'", ",", ".", "/", "\", "``"]
        keys.Push(k)
    Loop 12
        keys.Push("f" A_Index)
    for k in ["esc", "tab", "space", "enter", "backspace", "delete", "insert", "home", "end", "pgup", "pgdn"
        , "up", "down", "left", "right", "printscreen", "scrolllock", "pause"]
        keys.Push(k)
    for k in keys {
        for m in ["m", "h"] {
            if have.Has(k "|" m)
                continue
            raw := (StrLen(k) = 1) ? StrUpper(k) : StrTitle(k)
            CfgList.Push({cat: "Spare keys", mod: m, key: k, raw: raw, desc: "Unassigned (sends its chord)"
                , on: false, virtual: true})
        }
    }
}

HPVirtual(e) => (e.HasOwnProp("virtual") && e.virtual)

; ---------- small helpers ----------
HPActive(*) {
    try return IsObject(HP.gui) && WinActive("ahk_id " HP.gui.Hwnd)
    return false
}

HPFocusHwnd() {
    try return HP.gui.FocusedCtrl.Hwnd
    return 0
}

HPBtnZone(*) => HPActive() && (HP.zone = 1 || HP.zone = 2 || HP.zone = 4) && HPFocusHwnd() = HP.edit.Hwnd
HPEditZone(*) => HPActive() && HP.zone = 0 && HPFocusHwnd() = HP.edit.Hwnd
HPListZone(*) => HPActive() && HPFocusHwnd() = HP.lv.Hwnd

HPFocusEdit() {
    HP.quiet := true
    HP.edit.Focus()
    HP.quiet := false
}

HPFocusList() {
    HP.quiet := true
    HP.lv.Focus()
    HP.quiet := false
    HP.zone := 3
    if (HP.lv.GetCount() && HP.lv.GetNext() = 0)
        HP.lv.Modify(1, "Select Focus")
    HPDrawFrame()
}

HPEditFocus(*) {
    if HP.quiet
        return
    HP.zone := 0
    HPDrawFrame()
}

HPListFocus(*) {
    if HP.quiet
        return
    HP.zone := 3
    HPDrawFrame()
}

HPSetZone(z) {
    if (z = 3) {
        HPFocusList()
        return
    }
    HP.zone := z
    HPFocusEdit()
    HPDrawFrame()
}

; keys that can never be switched off from the popup
HPLocked(k) => (k = "caps|n" || k = "slash|m")

; ---------- keyboard ----------
HPSetupKeys() {
    static done := false
    if done
        return
    done := true
    HotIf HPActive
    for k in ["Escape", "Tab", "+Tab", "F6", "+F6", "^s", "^r", "^m", "^e", "^Delete", "^+Delete", "^Enter", "^NumpadEnter", "^f"]
        Hotkey k, HPKey.Bind(k)
    HotIf HPBtnZone
    for k in ["Left", "Right", "Up", "Down", "Home", "End", "Space", "Enter", "NumpadEnter"]
        Hotkey k, HPBtnKey.Bind(k)
    HotIf HPEditZone
    for k in ["Down", "Enter", "NumpadEnter"]
        Hotkey k, HPEditKey
    HotIf HPListZone
    for k in ["Space", "Enter", "NumpadEnter"]
        Hotkey k, HPListKey
    HotIf
}

HPKey(k, *) {
    switch k {
        case "Escape":
            HPClose()
        case "Tab", "F6":
            HPSetZone(Mod(HP.zone + 1, 5))
        case "+Tab", "+F6":
            HPSetZone(Mod(HP.zone + 4, 5))
        case "^s":
            HPSave()
        case "^r":
            HPReload()
        case "^m":
            HPToggleModify()
        case "^e":
            HPAddCode()
        case "^Delete":
            HPDeleteCode()
        case "^+Delete":
            HPDeleteAll()
        case "^Enter", "^NumpadEnter":
            HPToggleAll()
        case "^f":
            HPSetZone(0)
    }
}

HPEditKey(*) {
    HPSetZone(3)
}

HPListKey(*) {
    r := HP.lv.GetNext()
    if r
        HPToggleRow(r)
}

HPBtnKey(k, *) {
    switch HP.zone {
        case 1:
            switch k {
                case "Left":
                    HPPickMode("func")
                case "Right":
                    HPPickMode("key")
                case "Space", "Enter", "NumpadEnter":
                    HPPickMode(HP.mode = "func" ? "key" : "func")
                case "Down":
                    HPSetZone(2)
                case "Up":
                    HPSetZone(0)
            }
        case 2:
            n := HP.vis.Length
            switch k {
                case "Left":
                    HP.catFocus := Max(1, HP.catFocus - 1)
                case "Right":
                    HP.catFocus := Min(n, HP.catFocus + 1)
                case "Home":
                    HP.catFocus := 1
                case "End":
                    HP.catFocus := n
                case "Space", "Enter", "NumpadEnter":
                    if n
                        HPPickCat(HPCatNames()[HP.vis[HP.catFocus]])
                    return
                case "Down":
                    HPSetZone(3)
                    return
                case "Up":
                    HPSetZone(1)
                    return
            }
            HPDrawFrame()
        case 4:
            bv := HPBotVis()
            switch k {
                case "Left":
                    HP.botFocus := Max(1, HP.botFocus - 1)
                case "Right":
                    HP.botFocus := Min(bv.Length, HP.botFocus + 1)
                case "Space", "Enter", "NumpadEnter":
                    HPBotActivate(bv[Min(HP.botFocus, bv.Length)])
                    return
                case "Up":
                    HPSetZone(3)
                    return
                case "Down":
                    HPSetZone(0)
                    return
            }
            HPDrawFrame()
    }
}

; ---------- grouping ----------
HPGroupCat(cat) {
    c := StrLower(Trim(cat))
    switch c {
        case "system", "modifications":
            return "System"
        case "macro", "macro pad":
            return "Macros"
        case "text", "tables", "navigation", "copy / paste", "excel", "documents":
            return "Documents"
    }
    return StrTitle(Trim(cat))
}

HPGroup(key) {
    static syms := "-=[];',./\``"
    if RegExMatch(key, "^[a-z]$")
        return "Letters"
    if RegExMatch(key, "^[0-9]$")
        return "Numbers"
    if RegExMatch(key, "^f\d+$")
        return "F keys"
    if (StrLen(key) = 1 && InStr(syms, key))
        return "Symbols"
    if InStr(" enter esc space tab backspace delete insert home end pgup pgdn up down left right printscreen scrolllock pause ", " " key " ")
        return "Special keys"
    if InStr(" lb rb mb wheel m4 m5 moveup movedown moveleft moveright flickup flickdown flickleft flickright ", " " key " ")
        return "Mouse"
    return "Other"
}

HPKeyText(e) {
    m := e.mod
    pre := (m = "m") ? Chr(0x25C7) : (m = "h") ? Chr(0x2756) : (m = "n") ? "()" : "(" m ")"
    return pre e.raw
}

HPOnMark(e) => CfgK.Has(e.key "|" e.mod) ? Chr(0x25A0) : Chr(0x25A1)       ; filled = on, empty = off

; what the current view is allowed to show at all
HPVisible(e) {
    if (e.HasOwnProp("addHidden") && e.addHidden)      ; a duplicate of a key whose addendum is listed under Custom
        return false
    if HPVirtual(e)
        return HP.modify
    if (!HP.modify && !CfgK.Has(e.key "|" e.mod))
        return false
    return true
}

; does this entry belong to the selected category button?
HPMatch(e) {
    lc := StrLower(HP.cat)
    if (HP.mode = "func") {
        g := StrLower(HPGroupCat(e.cat))
        switch lc {
            case "start":
                return (g = "system")
            case "all":
                return !HPVirtual(e)
            case "switched off":
                return (!HPVirtual(e) && !CfgK.Has(e.key "|" e.mod))
            case "spare keys":
                return HPVirtual(e)
        }
        return (g = lc)
    }
    switch lc {
        case "all":
            return true
        case "plain keys":
            return (e.mod != "m" && e.mod != "h")
        case "meta only":
            return (e.mod = "m")
        case "hyper only":
            return (e.mod = "h")
    }
    return (StrLower(HPGroup(e.key)) = lc)
}

HPSearchMatch(e, q) {
    if (HP.mode = "key") {
        kq := RegExReplace(q, "^(\x{25C7}|\x{2756}|\([\^!#+]*\))")
        kq := CfgNorm(Trim(kq))
        if (kq = "")
            return true
        if (StrLen(kq) = 1)
            return (e.key = kq)
        return (e.key = kq || InStr(e.key, kq) = 1)
    }
    hay := " " e.key " " StrLower(e.desc)
    for tk in StrSplit(q, " ") {
        if (tk != "" && !InStr(hay, " " tk))
            return false
    }
    return true
}

HPSortKey(e) {
    static no := Map("Letters", 1, "Numbers", 2, "Symbols", 3, "Special keys", 4, "F keys", 5, "Mouse", 6, "Other", 7)
    mo := (e.mod = "n") ? 0 : (e.mod = "m") ? 1 : (e.mod = "h") ? 2 : 3
    return Format("{}{:-14}{}", no[HPGroup(e.key)], e.key, mo)
}

HPCatNames() => (HP.mode = "func") ? HP.fNames : HP.kNames
HPCatBtns() => (HP.mode = "func") ? HP.fBtns : HP.kBtns
HPModifyOnlyCat(n) => (HP.mode = "func" && (n = "Spare keys" || n = "Switched off"))

; ---------- building the list ----------
HPBuild() {
    q := StrLower(Trim(HP.edit.Value))
    lc := StrLower(HP.cat)
    list := []
    if (q != "") {
        for i, e in CfgList {
            if (HPVisible(e) && HPSearchMatch(e, q))
                list.Push(i)
        }
    } else if (HP.mode = "func" && lc = "documents") {
        used := Map()
        for sub in HP.subs {
            first := true
            for i, e in CfgList {
                if (!HPVisible(e) || StrLower(Trim(e.cat)) != sub)
                    continue
                if first {
                    list.Push(StrTitle(sub))
                    first := false
                }
                list.Push(i)
                used[i] := 1
            }
        }
        first := true
        for i, e in CfgList {
            if (!HPVisible(e) || used.Has(i) || StrLower(HPGroupCat(e.cat)) != "documents")
                continue
            if first {
                list.Push("Other")
                first := false
            }
            list.Push(i)
        }
    } else {
        for i, e in CfgList {
            if (HPVisible(e) && HPMatch(e))
                list.Push(i)
        }
    }
    if (HP.mode = "key") {
        s := ""
        for i in list
            s .= HPSortKey(CfgList[i]) "|" Format("{:04}", i) "`n"
        if (s != "") {
            s := Sort(RTrim(s, "`n"))
            list := []
            for line in StrSplit(s, "`n")
                list.Push(Integer(SubStr(line, InStr(line, "|", , -1) + 1)))
        }
    }
    HP.rows := list
    isStart := (q = "" && HP.mode = "func" && lc = "start")
    showSec := (q != "" || HP.mode = "key" || lc = "all" || lc = "switched off" || lc = "spare keys")
    HPLayout(showSec, isStart)
    lv := HP.lv
    lv.Opt("-Redraw")
    lv.Delete()
    for v in list {
        if (Type(v) = "String") {
            lv.Add("", "", "", Chr(0x25B8) " " v, "")
        } else {
            e := CfgList[v]
            lv.Add("", HP.modify ? HPOnMark(e) : "", HPKeyText(e), e.desc, StrTitle(e.cat))
        }
    }
    lv.Opt("+Redraw")
    HPMarks()
    HPStatus()
    HPDrawFrame()
}

HPLayout(showSec, isStart) {
    top := HP.lvTop
    on := HP.modify ? 38 : 0
    sec := showSec ? 120 : 0
    keyW := 120
    fnW := 700 - on - keyW - sec
    HP.intro.Visible := isStart
    ly := isStart ? top + 112 : top
    lvY := ly + 20
    HP.lv.Move(14, lvY, 732, HP.lvBottom - lvY)
    HP.lv.ModifyCol(1, on)
    HP.lv.ModifyCol(2, keyW)
    HP.lv.ModifyCol(3, fnW)
    HP.lv.ModifyCol(4, sec)
    x := 20
    HP.lab[1].Move(x, ly)
    HP.lab[1].Visible := HP.modify
    x += on
    HP.lab[2].Move(x, ly)
    x += keyW
    HP.lab[3].Move(x, ly)
    x += fnW
    HP.lab[4].Move(x, ly)
    HP.lab[4].Visible := showSec
}

; button painting: selected = blue, others dark grey (cached so nothing flickers)
HPPaint(c, sel) {
    key := sel ? "1" : "0"
    if (HP.pc.Has(c.Hwnd) && HP.pc[c.Hwnd] == key)
        return
    HP.pc[c.Hwnd] := key
    c.Opt("Background" (sel ? "1E62D0" : "303030"))
    c.SetFont("s9 Bold c" (sel ? "FFFFFF" : "C8C8C8"), "Segoe UI")
    c.Redraw()
}

HPMarks() {
    q := (Trim(HP.edit.Value) != "")
    names := HPCatNames()
    for i, b in HPCatBtns()
        HPPaint(b, (!q && names[i] = HP.cat))
    HPPaint(HP.seg[1], HP.mode = "func")
    HPPaint(HP.seg[2], HP.mode = "key")
    HPPaint(HP.bot[1], HP.modify)
    HPPaint(HP.bot[2], false)
    HPPaint(HP.bot[3], false)
    HPPaint(HP.bot[4], false)
    HPPaint(HP.bot[5], false)
}

; position the category buttons for the current mode (modify-only ones are left out unless Modify is on)
HPLayoutCats() {
    for b in HP.fBtns
        b.Visible := false
    for b in HP.kBtns
        b.Visible := false
    names := HPCatNames()
    HP.vis := []
    x := 14
    y := 52
    for i, b in HPCatBtns() {
        if (HPModifyOnlyCat(names[i]) && !HP.modify)
            continue
        w := HP.bw[b.Hwnd]
        if (x + w > 14 + 732) {
            x := 14
            y += 32
        }
        b.Move(x, y)
        b.Visible := true
        HP.vis.Push(i)
        x += w + 6
    }
    HP.catFocus := Max(1, Min(HP.catFocus, Max(1, HP.vis.Length)))
}

HPBotVis() {
    v := [HP.bot[1]]
    if HP.modify
        v.Push(HP.bot[2], HP.bot[4], HP.bot[5])
    v.Push(HP.bot[3])
    return v
}

HPLayoutBottom() {
    HP.bot[2].Visible := HP.modify
    HP.bot[4].Visible := HP.modify
    HP.bot[5].Visible := HP.modify
    HP.botFocus := Max(1, Min(HP.botFocus, HPBotVis().Length))
}

; amber focus frame (same idea as the symbol picker)
HPFrame(x, y, w, h) {
    HP.hl.Move(x - 3, y - 3, w + 6, h + 6)
    HP.hl.Redraw()
}

HPDrawFrame() {
    if !IsObject(HP.gui)
        return
    switch HP.zone {
        case 0:
            HP.edit.GetPos(&x, &y, &w, &h)
            HPFrame(x, y, w, h)
        case 1:
            HP.seg[1].GetPos(&x, &y, &w, &h)
            HP.seg[2].GetPos(&x2, &y2, &w2, &h2)
            HPFrame(x, y, x2 + w2 - x, h)
        case 2:
            if HP.vis.Length {
                HP.catFocus := Max(1, Min(HP.catFocus, HP.vis.Length))
                HPCatBtns()[HP.vis[HP.catFocus]].GetPos(&x, &y, &w, &h)
                HPFrame(x, y, w, h)
            }
        case 4:
            bv := HPBotVis()
            HP.botFocus := Max(1, Min(HP.botFocus, bv.Length))
            bv[HP.botFocus].GetPos(&x, &y, &w, &h)
            HPFrame(x, y, w, h)
        default:
            HP.hl.Move(-50, -50, 1, 1)
    }
}

HPStatus(*) {
    if !IsObject(HP.gui)
        return
    n := 0
    on := 0
    for v in HP.rows {
        if (Type(v) = "String")
            continue
        n++
        e := CfgList[v]
        if CfgK.Has(e.key "|" e.mod)
            on++
    }
    sel := ""
    r := HP.lv.GetNext()
    if (r && r <= HP.rows.Length && Type(HP.rows[r]) != "String") {
        e := CfgList[HP.rows[r]]
        sel := "   |   " HPKeyText(e)
    }
    HP.status.Text := n " shown" (HP.modify ? ", " on " on" : "") sel
}

; ---------- actions ----------
HPOnChange(*) {
    if HP.suppress
        return
    HP.zone := 0
    HPBuild()
}

HPClearSearch() {
    HP.suppress := true
    HP.edit.Value := ""
    HP.suppress := false
}

HPPickMode(m, *) {
    HP.mode := m
    HP.cat := (m = "func") ? "Start" : "All"
    HP.zone := 1
    HP.catFocus := 1
    HPClearSearch()
    HPFocusEdit()
    HPLayoutCats()
    HPBuild()
}

HPPickCat(name, *) {
    if (HPModifyOnlyCat(name) && !HP.modify)
        return
    HP.cat := name
    HPClearSearch()
    HPLayoutCats()
    names := HPCatNames()
    for j, i in HP.vis {
        if (names[i] = name)
            HP.catFocus := j
    }
    HP.zone := 2
    HPFocusEdit()
    HPBuild()
}

HPToggleModify(*) {
    HP.modify := !HP.modify
    if (!HP.modify && HP.mode = "func" && (HP.cat = "Spare keys" || HP.cat = "Switched off"))
        HP.cat := "Start"
    HPLayoutBottom()
    HPLayoutCats()
    HPBuild()
    HkTip("Modify " (HP.modify ? "on: Space / Enter switch keys, spare keys shown" : "off"), 1600)
}

HPBotActivate(c) {
    if (c.Hwnd = HP.bot[1].Hwnd)
        HPToggleModify()
    else if (c.Hwnd = HP.bot[2].Hwnd)
        HPSave()
    else if (c.Hwnd = HP.bot[4].Hwnd)
        HPAddCode()
    else if (c.Hwnd = HP.bot[5].Hwnd)
        HPDeleteCode()
    else
        HPReload()
}

HPSetState(k, on) {
    global CfgK
    if on
        CfgK[k] := true
    else if CfgK.Has(k)
        CfgK.Delete(k)
    for e in CfgList {
        if ((e.key "|" e.mod) = k)
            e.on := on
    }
    HP.dirty := true
}

HPRefreshRows() {
    for n, v in HP.rows {
        if (Type(v) != "String")
            HP.lv.Modify(n, "", HPOnMark(CfgList[v]))
    }
    HPStatus()
}

HPToggleRow(n) {
    if !HP.modify {
        HkTip("Press Modify (Ctrl+M) to switch keys on or off", 1800)
        return
    }
    v := HP.rows[n]
    if (Type(v) = "String")
        return
    e := CfgList[v]
    k := e.key "|" e.mod
    if HPLocked(k) {
        HkTip("That key stays on so you can't lock yourself out", 1800)
        return
    }
    HPSetState(k, !CfgK.Has(k))
    PleasantBeep()
    HPRefreshRows()
}

; Ctrl+Enter: if everything shown is on, switch it all off, otherwise switch it all on
HPToggleAll() {
    if !HP.modify {
        HkTip("Press Modify (Ctrl+M) first", 1500)
        return
    }
    allOn := true
    for v in HP.rows {
        if (Type(v) = "String")
            continue
        e := CfgList[v]
        k := e.key "|" e.mod
        if (!HPLocked(k) && !CfgK.Has(k)) {
            allOn := false
            break
        }
    }
    for v in HP.rows {
        if (Type(v) = "String")
            continue
        e := CfgList[v]
        k := e.key "|" e.mod
        if !HPLocked(k)
            HPSetState(k, !allOn)
    }
    PleasantBeep()
    HkTip("Shown keys switched " (allOn ? "off" : "on"), 1200)
    HPRefreshRows()
}

; Ctrl+S: write the on/off states back into the config (a ".bak" copy is made first).
; Spare keys you switched on are added under "== SPARE KEYS" at the end of the file.
HPSave() {
    file := ConfigPath()
    try {
        txt := FileRead(file, "UTF-8")
    } catch {
        HkTip("Could not read the config file", 2500)
        return false
    }
    try FileCopy file, file ".bak", 1
    symM := Chr(0x25C7)
    symH := Chr(0x2756)
    rx := "^(;?)\s*(" symM "|" symH "|\(([\^!#+]*)\))(\S+)"
    sect := ""
    out := []
    for line in StrSplit(txt, "`n") {
        cr := (SubStr(line, -1) = "`r") ? "`r" : ""
        t := Trim(line, " `t`r")
        if RegExMatch(t, "^\[(.+)\]$", &m) {
            sect := StrLower(m[1])
        } else if (sect = "keys" && RegExMatch(t, rx, &k)) {
            mod := (k[2] = symM) ? "m" : (k[2] = symH) ? "h" : (k[3] = "" ? "n" : k[3])
            want := CfgK.Has(CfgNorm(k[4]) "|" mod)
            isOn := (k[1] = "")
            if (want != isOn)
                line := (want ? RegExReplace(t, "^;\s*", "") : ";" t) cr
        }
        out.Push(line)
    }
    s := ""
    for i, l in out
        s .= (i > 1 ? "`n" : "") l
    add := ""
    newOnes := []
    for e in CfgList {
        isAdd := (e.HasOwnProp("addNew") && e.addNew)            ; has an addendum file but no config line yet
        if ((HPVirtual(e) && CfgK.Has(e.key "|" e.mod)) || isAdd) {
            on := CfgK.Has(e.key "|" e.mod)
            add .= (on ? "" : ";") Format("{:-16}", (e.mod = "m" ? symM : symH) e.raw)
                . (isAdd ? e.desc : "Sends its chord (no function yet)") "`r`n"
            newOnes.Push(e)
        }
    }
    if (add != "")
        s .= (InStr(s, "== SPARE KEYS") ? "" : "`r`n== SPARE KEYS`r`n") add
    try {
        f := FileOpen(file, "w", "UTF-8")
        f.Write(s)
        f.Close()
        for e in newOnes {
            e.virtual := false
            e.addNew := false
            if !AddHas(e.key, e.mod)
                e.desc := "Sends its chord (no function yet)"
        }
        HP.dirty := false
        HkTip("Saved to Hyperkey_config.txt (backup: .bak)", 2000)
        return true
    } catch {
        HkTip("Could not write the config file", 2500)
        return false
    }
}

; Ctrl+R / Reload button: reload the script (offers to save unsaved on/off changes first)
HPReload(*) {
    if HP.dirty {
        r := MsgBox("Save your on/off changes to the config before reloading?`n`nYes = save and reload`nNo = reload without saving`nCancel = stay here"
            , "Hyperkey Help", "YesNoCancel 0x40000")
        if (r = "Cancel")
            return
        if (r = "Yes" && !HPSave())
            return
    }
    HP.dirty := false
    Reload
}

; Ctrl+E / "Add code": give the selected key its own code file in Lib\Addendum and open it in Notepad.
; The file REPLACES whatever the key did before (delete it again to get that back). An existing file is just opened.
HPAddCode() {
    e := HPSelectedKey()
    if !IsObject(e)
        return
    k := e.key "|" e.mod
    if (k = "end|m" || k = "caps|n") {
        HkTip("That key stays as it is so you can't lock yourself out", 2200)
        return
    }
    wasSpare := HPVirtual(e)
    path := AddendumCreate(e.key, e.mod, wasSpare ? "" : (e.HasOwnProp("origDesc") ? e.origDesc : e.desc))
    if (wasSpare && !AddHas(e.key, e.mod)) {      ; a spare key: switch it on and put a line in the config
        e.addNew := true
        e.addendum := true
        e.virtual := false
        e.on := true
        e.cat := "Custom"
        e.desc := "Custom code (" (e.mod = "m" ? "Meta" : "Hyper") "_" AddName(e.key) ".ahk)"
        HPSetState(k, true)
        HPSave()
    }
    HPClose()
    AddendumOpen(path)
    HkTip("Edit and save the file, then press " Chr(0x2756) "R in Notepad (or " Chr(0x2756) "Esc) to load it", 4500)
}

; the key line that is selected in the list (Modify mode), or "" with a tip
HPSelectedKey() {
    if !HP.modify {
        HkTip("Press Modify (Ctrl+M) first", 1500)
        return ""
    }
    r := HP.lv.GetNext()
    if (!r || r > HP.rows.Length || Type(HP.rows[r]) = "String") {
        HkTip("Select a key in the list first", 1800)
        return ""
    }
    e := CfgList[HP.rows[r]]
    if (e.mod != "m" && e.mod != "h") {
        HkTip("Only " Chr(0x25C7) " and " Chr(0x2756) " keys can have an addendum", 2200)
        return ""
    }
    return e
}

; Ctrl+Delete / "Delete code": remove the addendum of the selected key (the file is moved to Lib\Addendum\_deleted).
; If nothing with an addendum is selected, offers to delete all of them.
HPDeleteCode() {
    if !HP.modify {
        HkTip("Press Modify (Ctrl+M) first", 1500)
        return
    }
    r := HP.lv.GetNext()
    e := ""
    if (r && r <= HP.rows.Length && Type(HP.rows[r]) != "String")
        e := CfgList[HP.rows[r]]
    if (!IsObject(e) || !e.HasOwnProp("addendum") || !e.addendum) {
        HkTip("That key has no addendum. Showing the option to delete all of them.", 1800)
        return HPDeleteAll()
    }
    k := e.key "|" e.mod
    name := HPKeyText(e)
    spare := (e.HasOwnProp("addNew") && e.addNew)
    if spare {
        if (MsgBox("Delete the addendum for " name "?`n`nThe file is moved to Lib\Addendum\_deleted, and the key goes back to unassigned (off)."
            , "Hyperkey Help", "YesNo Icon? 0x40000") != "Yes")
            return
        turnOff := true
    } else {
        orig := e.HasOwnProp("origDesc") ? e.origDesc : "its original function"
        ans := MsgBox("Delete the addendum for " name "?`n`nThe file is moved to Lib\Addendum\_deleted.`n`nYes  =  the key returns to its original function:`n      " orig "`nNo  =  the key is turned OFF`nCancel  =  keep the addendum"
            , "Hyperkey Help", "YesNoCancel Icon? 0x40000")
        if (ans = "Cancel")
            return
        turnOff := (ans = "No")
    }
    HPApplyDelete(e, turnOff)
    HPFinishDelete()
}

; Ctrl+Shift+Delete: remove every addendum
HPDeleteAll() {
    n := AddFiles.Count
    if !n {
        HkTip("There are no addendum files", 1800)
        return
    }
    ans := MsgBox("Delete ALL " n " addendum file" (n = 1 ? "" : "s") "?`n`nThe files are moved to Lib\Addendum\_deleted.`n`nYes  =  keys return to their original functions (spare keys become unassigned)`nNo  =  all those keys are turned OFF`nCancel  =  keep everything"
        , "Hyperkey Help", "YesNoCancel Icon? 0x40000")
    if (ans = "Cancel")
        return
    for e in CfgList {
        if (e.HasOwnProp("addendum") && e.addendum)
            HPApplyDelete(e, ans = "No")
    }
    HPFinishDelete()
}

; moves the file (once per key) and sets the key's on/off state
HPApplyDelete(e, turnOff) {
    k := e.key "|" e.mod
    AddendumDelete(e.key, e.mod)
    spare := (e.HasOwnProp("addNew") && e.addNew)
    if (turnOff || spare) {
        HPSetState(k, false)
        if spare
            e.desc := "Unassigned (addendum removed)"
    }
}

; save the config states, then reload so the original code is back
HPFinishDelete() {
    HPSave()
    HkTip("Addendum deleted: reloading Hyperkey...", 1500)
    HP.dirty := false
    Sleep 400
    Reload
}

HPClose(*) {
    if HP.dirty
        HkTip("On/off changes last until reload. Ctrl+S in the help saves them to the config.", 3500)
    try HP.gui.Destroy()
    HP.gui := ""
}

; ---------- the window ----------
HPMakeBtns(g, names) {
    arr := []
    for n in names {
        w := Max(56, 22 + StrLen(n) * 8)
        b := g.Add("Text", Format("x0 y0 w{} h28 Center +0x200 +0x100 +0x80 +Border Background303030 Hidden", w), n)
        b.OnEvent("Click", HPPickCat.Bind(n))
        HP.bw[b.Hwnd] := w
        arr.Push(b)
    }
    return arr
}

HelpPopup() {
    if IsObject(HP.gui) {
        was := HPActive()
        HPClose()
        if was
            return
    }
    HPSetupKeys()
    HP.dirty := false
    HP.mode := "func"
    HP.cat := "Start"
    HP.zone := 0
    HP.catFocus := 1
    HP.botFocus := 1
    HP.modify := false
    HP.suppress := false
    HP.quiet := false
    HP.pc := Map()
    HP.bw := Map()

    ; function categories: the fixed ones, then any extra sections found in the config
    fn := ["Start", "System", "Misc", "Macros", "Browser", "Documents", "Windows", "Gestures", "Custom"]
    have := Map()
    for n in fn
        have[StrLower(n)] := 1
    for e in CfgList {
        if HPVirtual(e)
            continue
        c := HPGroupCat(e.cat)
        if (c != "" && !have.Has(StrLower(c))) {
            have[StrLower(c)] := 1
            fn.Push(c)
        }
    }
    fn.Push("Spare keys", "Switched off", "All")
    HP.fNames := fn
    HP.kNames := ["All", "Letters", "Numbers", "Symbols", "Special keys", "F keys", "Mouse", "Plain keys", "Meta only", "Hyper only"]

    g := Gui("+AlwaysOnTop -MinimizeBox +ToolWindow", "Hyperkey Help")
    g.BackColor := "1E1E1E"
    g.MarginX := 14
    g.MarginY := 12
    DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 20, "Int*", 1, "UInt", 4)

    ; focus frame first, so it sits behind everything else
    HP.hl := g.Add("Text", "x-50 y-50 w10 h10 BackgroundFFB000")

    ; ---- search + function/key switch ----
    g.SetFont("s10 cFFFFFF", "Segoe UI")
    HP.edit := g.Add("Edit", "x14 y12 w300 h30 -E0x200 +Border Background2A2A2A", "")
    SendMessage(0x1501, 1, StrPtr("Type to search keys and functions..."), HP.edit.Hwnd)
    HP.edit.OnEvent("Change", HPOnChange)
    HP.edit.OnEvent("Focus", HPEditFocus)

    g.SetFont("s9 Bold cC8C8C8", "Segoe UI")
    HP.seg := []
    for i, t in ["By function", "By key"] {
        s := g.Add("Text", Format("x{} y12 w104 h30 Center +0x200 +0x100 +0x80 +Border Background303030", 326 + (i - 1) * 104), t)
        s.OnEvent("Click", HPPickMode.Bind(i = 1 ? "func" : "key"))
        HP.seg.Push(s)
    }

    ; ---- category buttons ----
    g.SetFont("s9 Bold cC8C8C8", "Segoe UI")
    HP.fBtns := HPMakeBtns(g, HP.fNames)
    HP.kBtns := HPMakeBtns(g, HP.kNames)

    ; ---- start-screen notes ----
    M := Chr(0x25C7)
    H := Chr(0x2756)
    arr := Chr(0x21D1) " " Chr(0x21D3) " " Chr(0x21D0) " " Chr(0x21D2)
    g.SetFont("s9 Norm cDDDDDD", "Segoe UI")
    HP.intro := g.Add("Text", Format("x14 y{} w732 h106", HP.lvTop)
        , M " Meta = hold Caps Lock            " H " Hyper = hold Caps Lock + Shift`n"
        . "() = no modifier (a plain key)        (^) Ctrl      (!) Alt      (#) Win      (+) Shift`n"
        . "Examples:   " M "N = Caps + N        " H "N = Caps + Shift + N        (^)H = Ctrl + H`n"
        . "Mouse:   LB / MB / RB = left / middle / right button    M4 / M5 = side buttons    " arr " = flick directions`n"
        . "Press Modify (Ctrl+M) to switch keys on or off and to see unused (spare) keys.")

    ; ---- column labels (own dark labels, no white list header) ----
    g.SetFont("s8 Bold cAAAAAA", "Segoe UI")
    HP.lab := []
    for t in ["On", "Key", "Function", "Section"]
        HP.lab.Push(g.Add("Text", Format("x14 y{} w120 h16", HP.lvTop), t))

    ; ---- list ----
    g.SetFont("s10 cFFFFFF", "Segoe UI")
    lv := g.Add("ListView", Format("x14 y{} w732 h300 -Multi -Hdr Background1E1E1E cFFFFFF", HP.lvTop + 20)
        , ["On", "Key", "Function", "Section"])
    DllCall("uxtheme\SetWindowTheme", "Ptr", lv.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)
    SendMessage(0x1001, 0, 0x1E1E1E, lv)
    SendMessage(0x1026, 0, 0x1E1E1E, lv)
    SendMessage(0x1024, 0, 0xFFFFFF, lv)
    lv.OnEvent("ItemSelect", HPStatus)
    lv.OnEvent("Focus", HPListFocus)
    HP.lv := lv

    ; ---- bottom row ----
    sy := HP.lvBottom + 6
    g.SetFont("s9 Norm cAAAAAA", "Segoe UI")
    HP.status := g.Add("Text", Format("x14 y{} w230 h22 +0x200", sy + 3), "")
    g.SetFont("s9 Bold cC8C8C8", "Segoe UI")
    HP.bot := []
    for i, t in ["Modify", "Save", "Reload", "Add code", "Delete code"] {   ; shown as Modify, Save, Add code, Delete code, Reload
        pos := [1, 2, 5, 3, 4][i]
        b := g.Add("Text", Format("x{} y{} w94 h28 Center +0x200 +0x100 +0x80 +Border Background303030"
            , 14 + 732 - 5 * 100 + 6 + (pos - 1) * 100, sy), t)
        HP.bot.Push(b)
    }
    HP.bot[1].OnEvent("Click", HPToggleModify)
    HP.bot[2].OnEvent("Click", (*) => HPSave())
    HP.bot[3].OnEvent("Click", HPReload)
    g.SetFont("s8 Norm c808080", "Segoe UI")
    g.Add("Text", Format("x14 y{} w732 h32", sy + 36)
        , "Type to search  ·  Tab / F6: next area  ·  Left / Right: along a row  ·  Up / Down: between rows  ·  Esc: close`n"
        . "Modify (Ctrl+M): Space / Enter switch a key  ·  Ctrl+Enter: switch all shown  ·  Ctrl+S: save  ·  Ctrl+E: add / edit code  ·  Ctrl+Del: delete code  ·  Ctrl+R: reload")

    g.OnEvent("Close", HPClose)
    g.OnEvent("Escape", HPClose)
    HP.gui := g
    HPLayoutBottom()
    HPLayoutCats()
    HPBuild()

    CoordMode "Mouse", "Screen"
    MouseGetPos(&mxp, &myp)
    g.Show("AutoSize Hide")
    g.GetPos(, , &gW, &gH)
    mon := 1
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        if (mxp >= l && mxp <= r && myp >= t && myp <= b)
            mon := A_Index
    }
    MonitorGetWorkArea(mon, &mL, &mT, &mR, &mB)
    g.Show(Format("x{} y{}", mL + (mR - mL - gW) // 2, mT + (mB - mT - gH) // 2))
    try WinActivate "ahk_id " g.Hwnd
    HPFocusEdit()
    HPDrawFrame()
}