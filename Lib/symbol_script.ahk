#Requires AutoHotkey v2.0
#SingleInstance Force

^!+#Insert:: SPShow()          ; Hyper + Insert
^!Insert:: SPShow()            ; Ctrl+Alt+Insert (works on its own, without Hyper)

; ======================================================================
;  SETTINGS: edit these
; ======================================================================
global SPCols := 10, SPRows := 6                         ; symbols per row (keep at 8 or more) and visible rows
global SPcw := 44, SPch := 40, SPgap := 4, SPmx := 16     ; cell width, cell height, spacing, side margin
global SPMaxRecent := 30                                  ; how many recents are remembered (this session)
global SPStartRow := "pins"                               ; top row when the window opens: "pins" or "recent"
global SPStartPins := ""                                  ; your pins, separated by |   e.g. "é|→|—|U+000A"
                                                          ; (a glyph, or U+XXXX for invisible characters)
; Pins, recents and the Pins/Recent choice you change while using it last until the script reloads.
; To keep pins permanently, add them to SPStartPins above.

; ---- derived layout (no need to edit) ----
global SPPer := SPCols * SPRows
global SPgridW := SPCols * SPcw + (SPCols - 1) * SPgap
global SProwY := 12
global SPlabW := SPcw + 14
global SPcloseW := SPcw
global SPslotX0 := SPmx + SPlabW + SPgap
global SPslots := (SPgridW - SPlabW - SPcloseW - 2 * SPgap + SPgap) // (SPcw + SPgap)
global SPsearchY := SProwY + SPch + 22
global SPgridTop := SPsearchY + 32 + 14

global SPCats := [["symbols", "Symbols"], ["arrows", "Arrows"], ["money", "Money"], ["math", "Math"]
    , ["accents", "Accents"], ["special", "Special"], ["all", "All"]]
global SPAll := [], SPById := Map(), SPPins := [], SPRecent := []
global SP := {gui: "", edit: "", cells: [], cellKey: [], cellMap: Map()
    , rowCells: [], rowKey: [], rowMap: Map(), rowNums: [], rowLabel: "", lblKey: ""
    , cats: [], catKey: [], close: "", up: "", down: "", scKey: "", view: []
    , idx: 1, scroll: 0, zone: 1, catFocus: 1, cat: "all", query: "", suppress: false, prevWin: 0
    , rowMode: "pins", rowIdx: 1, rowScroll: 0, hold: false, shown: 0
    , hlGrid: "", hlDrop: "", hlFocus: "", pvGlyph: "", pvName: "", pvSub: ""}

SPInit()

; ======================================================================
;  Setup
; ======================================================================
SPInit() {
    SPLoadData()
    SP.rowMode := (SPStartRow = "recent") ? "recent" : "pins"
    for tok in StrSplit(SPStartPins, "|") {
        id := SPTokenId(Trim(tok))
        if (id != "" && SPById.Has(id) && !SPPinIndex(id))
            SPPins.Push(id)
    }
    SPSetupKeys()
}

; turns a pin entry from SPStartPins into the internal symbol id
SPTokenId(tok) {
    if (tok = "")
        return ""
    if (SubStr(tok, 1, 4) = "KEY:")
        return tok
    id := ""
    if (SubStr(tok, 1, 2) = "U+") {
        for part in StrSplit(tok, " ")
            id .= (id = "" ? "" : "-") Format("{:04X}", Integer("0x" SubStr(part, 3)))
        return id
    }
    for ch in StrSplit(tok)
        id .= (id = "" ? "" : "-") Format("{:04X}", Ord(ch))
    return id
}

SPActive(*) {
    try return IsObject(SP.gui) && WinActive("ahk_id " SP.gui.Hwnd)
    return false
}
SPNav(*) => SPActive() && SP.zone != 1          ; not while typing in the search box
SPRowZone(*) => SPActive() && SP.zone = 0       ; only on the pins/recents row

SPSetupKeys() {
    HotIf SPActive
    for k in ["Tab", "+Tab", "F6", "+F6", "Up", "Down", "PgUp", "PgDn", "Enter", "+Enter", "NumpadEnter"
        , "+NumpadEnter", "Escape", "!p", "WheelUp", "WheelDown"]
        Hotkey k, SPKey.Bind(k)
    Loop 9
        Hotkey "!" A_Index, SPPinNum.Bind(A_Index)
    Hotkey "~LButton", SPLDown
    Hotkey "~RButton", SPRDown
    HotIf SPNav
    for k in ["Left", "Right", "Home", "End", "Space", "+Space"]
        Hotkey k, SPKey.Bind(k)
    HotIf SPRowZone
    for k in ["^Left", "^Right", "Delete"]
        Hotkey k, SPKey.Bind(k)
    HotIf
}

SPSlotX(s) => SPslotX0 + (s - 1) * (SPcw + SPgap)
SPRowList() => (SP.rowMode = "pins") ? SPPins : SPRecent

; Close the window when it loses focus (clicking away)
SPWatch() {
    if !IsObject(SP.gui) {
        SetTimer SPWatch, 0
        return
    }
    if (SP.hold || A_TickCount - SP.shown < 700)
        return
    if !WinActive("ahk_id " SP.gui.Hwnd)
        SPClose()
}

; ======================================================================
;  Keyboard.
;  Zones: 0 = pins/recents row, 1 = search, 2 = results, 3 = scroll up box, 4 = scroll down box,
;         5 = categories, 6 = close button
;  Tab order: pins row > search > results > scroll up > scroll down > each category > close > pins row
;  (the scroll boxes only exist when there are more symbols than fit)
; ======================================================================
SPKey(k, *) {
    n := SP.view.Length
    switch k {
        case "Tab", "F6":
            return SPTabStep(1)
        case "+Tab", "+F6":
            return SPTabStep(-1)
        case "Escape":
            return SPClose()
        case "!p":
            return SPTogglePin()
        case "^Left":
            return SPMovePinKey(-1)
        case "^Right":
            return SPMovePinKey(1)
        case "Delete":
            return SPRemoveRowItem()
        case "Enter", "NumpadEnter":
            return SPActivate(false)
        case "+Enter", "+NumpadEnter":
            return SPActivate(true)
        case "Space", "+Space":
            switch SP.zone {
                case 0:
                    return SPToggleRowMode()
                case 3, 4, 6:
                    return SPActivate(false)
                default:
                    return SPNextCat((k = "+Space") ? -1 : 1)
            }
        case "Down":
            switch SP.zone {
                case 0:
                    SP.zone := 1
                case 1:
                    if n
                        SP.zone := 2
                    else
                        SPEnterCats()
                case 2:
                    if ((SP.idx - 1) // SPCols < (n - 1) // SPCols)
                        SP.idx := Min(SP.idx + SPCols, n)
                    else
                        SPEnterCats()
                case 3, 4:
                    SPEnterCats()
                case 5:
                    SP.zone := 0
                case 6:
                    SP.zone := 1
            }
        case "Up":
            switch SP.zone {
                case 0:
                    SPEnterCats()
                case 1:
                    SP.zone := 0
                case 2:
                    if (SP.idx <= SPCols)
                        SP.zone := 1
                    else
                        SP.idx -= SPCols
                case 3, 4:
                    SP.zone := n ? 2 : 1
                case 5:
                    SP.zone := n ? 2 : 1
                case 6:
                    SPEnterCats()
            }
        case "Left", "Right":
            d := (k = "Left") ? -1 : 1
            switch SP.zone {
                case 0:
                    if (d > 0 && SP.rowIdx >= SPRowList().Length)
                        SP.zone := 6
                    else
                        SP.rowIdx += d
                case 2:
                    SP.idx += d
                case 3, 4:
                    SP.zone := (d < 0) ? 3 : 4
                case 5:
                    SP.catFocus := Min(Max(SP.catFocus + d, 1), SPCats.Length)
                case 6:
                    if (d < 0) {
                        SP.zone := 0
                        SP.rowIdx := 99999
                    }
            }
        case "Home":
            switch SP.zone {
                case 0:
                    SP.rowIdx := 1
                case 2:
                    SP.idx := ((SP.idx - 1) // SPCols) * SPCols + 1
                case 5:
                    SP.catFocus := 1
            }
        case "End":
            switch SP.zone {
                case 0:
                    SP.rowIdx := 99999
                case 2:
                    SP.idx := Min(n, ((SP.idx - 1) // SPCols) * SPCols + SPCols)
                case 5:
                    SP.catFocus := SPCats.Length
            }
        case "PgUp", "PgDn":
            if (n > SPPer) {
                SPPage((k = "PgUp") ? -1 : 1)
                if (SP.zone != 3 && SP.zone != 4)
                    SP.zone := 2
            }
        case "WheelUp", "WheelDown":
            if (n > SPPer) {
                maxS := Max(0, Ceil(n / SPCols) - SPRows)
                SP.scroll := Min(maxS, Max(0, SP.scroll + ((k = "WheelUp") ? -1 : 1)))
                r := (SP.idx - 1) // SPCols
                if (r < SP.scroll)
                    SP.idx := Min(n, SP.scroll * SPCols + Mod(SP.idx - 1, SPCols) + 1)
                else if (r >= SP.scroll + SPRows)
                    SP.idx := (SP.scroll + SPRows - 1) * SPCols + Mod(SP.idx - 1, SPCols) + 1
            }
    }
    SPRefresh()
}

SPEnterCats() {
    SP.zone := 5
    SP.catFocus := SPCatIndex()
}

; one page = SPRows rows
SPPage(d) {
    n := SP.view.Length
    if (n <= SPPer)
        return
    maxS := Ceil(n / SPCols) - SPRows
    ns := Min(maxS, Max(0, SP.scroll + d * SPRows))
    delta := ns - SP.scroll
    SP.scroll := ns
    SP.idx := Min(n, Max(1, SP.idx + delta * SPCols))
}

SPStops() {
    s := [[0, 0], [1, 0]]
    if SP.view.Length
        s.Push([2, 0])
    if (SP.view.Length > SPPer)
        s.Push([3, 0], [4, 0])
    Loop SPCats.Length
        s.Push([5, A_Index])
    s.Push([6, 0])
    return s
}

SPTabStep(d) {
    s := SPStops()
    cur := 0
    for i, st in s {
        if (st[1] = SP.zone && (SP.zone != 5 || st[2] = SP.catFocus)) {
            cur := i
            break
        }
    }
    if !cur
        cur := 2
    i := Mod(cur - 1 + d + s.Length, s.Length) + 1
    SP.zone := s[i][1]
    if (SP.zone = 5)
        SP.catFocus := s[i][2]
    SPRefresh()
}

; Enter / Shift+Enter (keep = stay open after inserting)
SPActivate(keep) {
    switch SP.zone {
        case 0:
            items := SPRowList()
            if (SP.rowIdx >= 1 && SP.rowIdx <= items.Length)
                SPInsert(SPById[items[SP.rowIdx]], keep)
        case 3:
            SPPage(-1)
            SPRefresh()
        case 4:
            SPPage(1)
            SPRefresh()
        case 5:
            SPSetCat(SPCats[SP.catFocus][1], 2)
        case 6:
            SPClose()
        default:
            SPPick(keep)
    }
}

SPPick(keep := false) {
    if SP.view.Length
        SPInsert(SP.view[SP.idx], keep)
}

SPCatIndex() {
    for i, c in SPCats
        if (c[1] = SP.cat)
            return i
    return 1
}

SPNextCat(d) {
    i := Mod(SPCatIndex() - 1 + d + SPCats.Length, SPCats.Length) + 1
    SPSetCat(SPCats[i][1])
}

SPSetCat(key, zone := -1) {
    SP.cat := key
    SP.suppress := true
    SP.edit.Value := ""
    SP.suppress := false
    SP.query := ""
    SP.idx := 1
    SP.scroll := 0
    if (zone >= 0)
        SP.zone := zone
    if (SP.zone = 5)
        SP.catFocus := SPCatIndex()
    SPBuildView()
    SPRefresh()
}

SPCatClick(key, *) => SPSetCat(key, 2)

SPOnChange(*) {
    if SP.suppress
        return
    raw := SP.edit.Value
    if (raw != "" && Trim(raw) = "") {
        ; a space typed into an empty search box changes category instead of becoming a character
        SPNextCat(GetKeyState("Shift", "P") ? -1 : 1)
        return
    }
    SP.query := Trim(raw)
    SP.zone := 1
    SP.idx := 1
    SP.scroll := 0
    SPBuildView()
    SPRefresh()
}

; ======================================================================
;  Mouse: click = insert, right-click = pin/unpin, drag pins to reorder,
;  drag a result onto the row to pin it
; ======================================================================
SPLDown(*) {
    MouseGetPos(&x0, &y0, , &hc, 2)
    if SP.cellMap.Has(hc) {
        a := SP.scroll * SPCols + SP.cellMap[hc]
        if (a > SP.view.Length)
            return
        e := SP.view[a]
        src := "grid"
    } else if SP.rowMap.Has(hc) {
        a := SP.rowScroll + SP.rowMap[hc]
        items := SPRowList()
        if (a > items.Length)
            return
        e := SPById[items[a]]
        src := "row"
    } else
        return
    moved := false
    while GetKeyState("LButton", "P") {
        MouseGetPos(&x, &y, , &h2, 2)
        if (!moved && (Abs(x - x0) > 6 || Abs(y - y0) > 6))
            moved := true
        if moved
            SPDropFrame(h2)
        Sleep 15
    }
    SP.hlDrop.Move(-50, -50, 1, 1)
    if !moved {
        if (src = "grid") {
            SP.idx := a
            SP.zone := 2
            SPPick(false)
        } else {
            SP.rowIdx := a
            SP.zone := 0
            SPInsert(e, false)
        }
        return
    }
    MouseGetPos(, , , &h3, 2)
    onSlot := SP.rowMap.Has(h3)
    if !(onSlot || h3 = SP.rowLabel.Hwnd)
        return
    if (src = "row") {
        if (SP.rowMode = "pins" && onSlot)
            SPMovePin(a, Min(SP.rowScroll + SP.rowMap[h3], SPPins.Length))
    } else {
        to := (onSlot && SP.rowMode = "pins") ? SP.rowScroll + SP.rowMap[h3] : SPPins.Length + 1
        SPPinInsertAt(e, to)
    }
}

SPRDown(*) {
    MouseGetPos(, , , &hc, 2)
    if SP.cellMap.Has(hc) {
        a := SP.scroll * SPCols + SP.cellMap[hc]
        if (a > SP.view.Length)
            return
        SP.idx := a
        SPPinToggle(SP.view[a])
    } else if SP.rowMap.Has(hc) {
        a := SP.rowScroll + SP.rowMap[hc]
        items := SPRowList()
        if (a > items.Length)
            return
        SPPinToggle(SPById[items[a]])
    }
}

SPDropFrame(h) {
    if SP.rowMap.Has(h)
        SP.hlDrop.Move(SPSlotX(SP.rowMap[h]) - 3, SProwY - 3, SPcw + 6, SPch + 6)
    else
        SP.hlDrop.Move(-50, -50, 1, 1)
}

; ======================================================================
;  Pins, recents, insert  (kept in memory for the session)
; ======================================================================
SPPinIndex(id) {
    for i, p in SPPins
        if (p = id)
            return i
    return 0
}

SPAddRecent(id) {
    for i, v in SPRecent {
        if (v = id) {
            SPRecent.RemoveAt(i)
            break
        }
    }
    SPRecent.InsertAt(1, id)
    while (SPRecent.Length > SPMaxRecent)
        SPRecent.Pop()
}

SPTogglePin() {                       ; Alt+P
    if (SP.zone = 0) {
        items := SPRowList()
        if (SP.rowIdx < 1 || SP.rowIdx > items.Length)
            return
        e := SPById[items[SP.rowIdx]]
    } else {
        if !SP.view.Length
            return
        e := SP.view[SP.idx]
    }
    SPPinToggle(e)
}

SPPinToggle(e) {
    pn := SPPinIndex(e.id)
    if pn
        SPPins.RemoveAt(pn)
    else
        SPPins.Push(e.id)
    SPRefresh()
}

SPPinInsertAt(e, to) {
    pn := SPPinIndex(e.id)
    if pn
        SPPins.RemoveAt(pn)
    if (to > SPPins.Length)
        SPPins.Push(e.id)
    else
        SPPins.InsertAt(Max(to, 1), e.id)
    SPRefresh()
}

SPMovePin(from, to) {
    if (from = to || from < 1 || to < 1 || from > SPPins.Length || to > SPPins.Length)
        return
    id := SPPins.RemoveAt(from)
    SPPins.InsertAt(to, id)
    SP.rowIdx := to
    SPRefresh()
}

SPMovePinKey(d) {
    if (SP.rowMode = "pins" && SP.rowIdx <= SPPins.Length)
        SPMovePin(SP.rowIdx, SP.rowIdx + d)
    SPRefresh()
}

SPRemoveRowItem() {
    items := SPRowList()
    if (SP.rowIdx < 1 || SP.rowIdx > items.Length)
        return
    items.RemoveAt(SP.rowIdx)
    SPRefresh()
}

SPToggleRowMode() {
    SP.rowMode := (SP.rowMode = "pins") ? "recent" : "pins"
    SP.rowIdx := 1
    SP.rowScroll := 0
    SPRefresh()
}

SPPinNum(n, *) {
    if (n <= SPPins.Length)
        SPInsert(SPById[SPPins[n]], false)
}

SPInsert(e, keep := false) {
    SPAddRecent(e.id)
    prev := SP.prevWin
    if keep
        SP.hold := true                 ; stops the click-away check while focus moves
    else
        SPClose()
    saved := ""
    if (e.key = "") {
        saved := ClipboardAll()
        A_Clipboard := e.text
        ClipWait 1
    }
    if (prev && WinExist("ahk_id " prev)) {
        WinActivate "ahk_id " prev
        WinWaitActive "ahk_id " prev, , 1
    }
    Sleep 80
    if (e.key != "")
        SendEvent e.key
    else {
        SendEvent "^v"
        Sleep 300
        A_Clipboard := saved
    }
    if (keep && IsObject(SP.gui)) {
        SPRefresh()
        try WinActivate "ahk_id " SP.gui.Hwnd
        SP.shown := A_TickCount
        SP.hold := false
    }
}

SPClose(*) {
    SetTimer SPWatch, 0
    try SP.gui.Destroy()
    SP.gui := ""
}

; ======================================================================
;  View building and drawing
; ======================================================================
SPBuildView() {
    q := StrLower(SP.query)
    if (q != "") {
        ; search always looks across every category; each typed word must start a word in the name/keywords
        t1 := [], t2 := [], t3 := []
        toks := StrSplit(q, " ")
        for e in SPAll {
            ok := true
            for tk in toks {
                if (tk != "" && !InStr(" " e.hay, " " tk)) {
                    ok := false
                    break
                }
            }
            if !ok
                continue
            if (e.text == SP.query)
                t1.Push(e)                              ; the exact symbol typed
            else if InStr(" " e.lname, " " q)
                t2.Push(e)                              ; name starts with the whole query
            else
                t3.Push(e)
        }
        v := []
        v.Push(t1*)
        v.Push(t2*)
        v.Push(t3*)
        SP.view := v
    } else if (SP.cat = "all")
        SP.view := SPAll
    else {
        v := []
        for e in SPAll
            if (e.cat = SP.cat)
                v.Push(e)
        SP.view := v
    }
}

SPRefresh() {
    static busy := false, again := false
    if busy {
        again := true
        return
    }
    busy := true
    try {
        Loop {
            again := false
            SPDraw()
            if !again
                break
        }
    } finally
        busy := false
}

SPCodeText(e) {
    if (e.key != "")
        return "sends " e.key
    out := ""
    for ch in StrSplit(e.text)
        out .= (out = "" ? "" : " ") "U+" Format("{:04X}", Ord(ch))
    return out
}

SPPaintCell(t, keys, i, txt, bg, fg, sz) {
    key := txt "|" bg "|" fg "|" sz
    if (keys[i] == key)
        return
    keys[i] := key
    t.Opt("Background" bg)
    t.SetFont("c" fg " s" sz " Norm", "Segoe UI Symbol")
    t.Text := txt
    t.Redraw()
}

SPDraw() {
    if !IsObject(SP.gui)
        return
    n := SP.view.Length
    rows := Ceil(n / SPCols)
    maxS := Max(0, rows - SPRows)
    sc := (n > SPPer)
    if (n = 0)
        SP.idx := 0
    else {
        SP.idx := Min(Max(SP.idx, 1), n)
        r := (SP.idx - 1) // SPCols
        if (r < SP.scroll)
            SP.scroll := r
        else if (r >= SP.scroll + SPRows)
            SP.scroll := r - SPRows + 1
    }
    SP.scroll := Max(0, Min(SP.scroll, maxS))
    if (!sc && (SP.zone = 3 || SP.zone = 4))
        SP.zone := n ? 2 : 1
    if (SP.zone = 2 && n = 0)
        SP.zone := 1

    ; ---- results grid ----
    Loop SPPer {
        i := A_Index
        a := SP.scroll * SPCols + i
        if (a <= n) {
            e := SP.view[a]
            fg := SPPinIndex(e.id) ? "FFC857" : "FFFFFF"
            bg := "303030"
            txt := e.disp
            sz := (StrLen(txt) > 1) ? 9 : 16
        } else {
            fg := "FFFFFF", bg := "1E1E1E", txt := "", sz := 16
        }
        SPPaintCell(SP.cells[i], SP.cellKey, i, txt, bg, fg, sz)
    }
    if n {
        a0 := SP.idx - SP.scroll * SPCols - 1
        SP.hlGrid.Move(SPmx + Mod(a0, SPCols) * (SPcw + SPgap) - 3, SPgridTop + (a0 // SPCols) * (SPch + SPgap) - 3
            , SPcw + 6, SPch + 6)
        SP.hlGrid.Opt("Background" (SP.zone = 2 ? "FFB000" : "7A5C00"))
        SP.hlGrid.Redraw()
    } else
        SP.hlGrid.Move(-50, -50, 1, 1)

    ; ---- scroll boxes (only when there is more than one page) ----
    sk := Format("{}|{}|{}", sc, SP.scroll > 0, SP.scroll < maxS)
    if (SP.scKey != sk) {
        SP.scKey := sk
        SP.up.Visible := sc
        SP.down.Visible := sc
        SP.up.SetFont("s10 Norm c" (SP.scroll > 0 ? "FFFFFF" : "686868"), "Segoe MDL2 Assets")
        SP.down.SetFont("s10 Norm c" (SP.scroll < maxS ? "FFFFFF" : "686868"), "Segoe MDL2 Assets")
        SP.up.Redraw()
        SP.down.Redraw()
    }

    ; ---- pins / recents row ----
    items := SPRowList()
    m := items.Length
    SP.rowIdx := Min(Max(SP.rowIdx, 1), Max(m, 1))
    if (m > 0) {
        if (SP.rowIdx <= SP.rowScroll)
            SP.rowScroll := SP.rowIdx - 1
        else if (SP.rowIdx > SP.rowScroll + SPslots)
            SP.rowScroll := SP.rowIdx - SPslots
    }
    SP.rowScroll := Max(0, Min(SP.rowScroll, Max(0, m - SPslots)))
    isPins := (SP.rowMode = "pins")
    Loop SPslots {
        i := A_Index
        a := SP.rowScroll + i
        if (a <= m) {
            e := SPById[items[a]]
            txt := e.disp
            bg := "303030"
            sz := (StrLen(txt) > 1) ? 9 : 16
        } else {
            txt := "", bg := "1E1E1E", sz := 16
        }
        SPPaintCell(SP.rowCells[i], SP.rowKey, i, txt, bg, "FFFFFF", sz)
        num := (isPins && a <= m && a <= 9) ? String(a) : ""
        if (SP.rowNums[i].Text != num)
            SP.rowNums[i].Text := num
    }
    lbl := isPins ? "Pins" : "Recent"
    if (SP.lblKey != lbl) {
        SP.lblKey := lbl
        SP.rowLabel.Text := lbl
    }

    ; ---- categories ----
    for i, c in SPCats {
        sel := (c[1] = SP.cat && SP.query = "")
        k := sel ? "1" : "0"
        if (SP.catKey[i] != k) {
            SP.catKey[i] := k
            b := SP.cats[i]
            b.Opt("Background" (sel ? "1E62D0" : "303030"))
            b.SetFont("s9 Bold c" (sel ? "FFFFFF" : "C8C8C8"), "Segoe UI")
            b.Redraw()
        }
    }

    ; ---- focus frame for everything that is not the results grid ----
    switch SP.zone {
        case 0:
            SP.hlFocus.Move(SPSlotX(Max(SP.rowIdx - SP.rowScroll, 1)) - 3, SProwY - 3, SPcw + 6, SPch + 6)
        case 1:
            SP.hlFocus.Move(SPmx - 3, SPsearchY - 3, SPgridW + 6, 32 + 6)
        case 3, 4, 5, 6:
            ctl := (SP.zone = 3) ? SP.up : (SP.zone = 4) ? SP.down : (SP.zone = 6) ? SP.close : SP.cats[SP.catFocus]
            ctl.GetPos(&cx, &cy, &cw, &chh)
            SP.hlFocus.Move(cx - 3, cy - 3, cw + 6, chh + 6)
        default:
            SP.hlFocus.Move(-50, -50, 1, 1)
    }
    SP.hlFocus.Redraw()

    ; ---- preview ----
    if n {
        e := SP.view[SP.idx]
        L := StrLen(e.disp)
        SP.pvGlyph.SetFont("s" (L > 2 ? 10 : (L > 1 ? 14 : 26)) " cFFFFFF Norm", "Segoe UI Symbol")
        SP.pvGlyph.Text := e.disp
        SP.pvName.Text := e.name
        pn := SPPinIndex(e.id)
        tag := pn ? ("Pinned" . (pn <= 9 ? " (Alt+" pn ")" : "")) : "Alt+P to pin"
        SP.pvSub.Text := SPCodeText(e) "   ·   " SP.idx " of " n "   ·   " tag
    } else {
        SP.pvGlyph.Text := ""
        SP.pvName.Text := "No matches"
        SP.pvSub.Text := ""
    }
}

; ======================================================================
;  The window
; ======================================================================
SPShow() {
    if IsObject(SP.gui) {
        if SPActive() {
            SPClose()
            return
        }
        SPClose()
    }
    SP.prevWin := WinExist("A")
    SP.cells := [], SP.cellKey := [], SP.cellMap := Map()
    SP.rowCells := [], SP.rowKey := [], SP.rowMap := Map(), SP.rowNums := []
    SP.cats := [], SP.catKey := []
    SP.query := "", SP.zone := 1, SP.idx := 1, SP.scroll := 0, SP.cat := "all"
    SP.rowIdx := 1, SP.rowScroll := 0, SP.lblKey := "", SP.scKey := "", SP.hold := false
    SP.catFocus := SPCatIndex()

    g := Gui("+AlwaysOnTop -MinimizeBox +ToolWindow", "Symbol Chooser")
    g.BackColor := "1E1E1E"
    g.MarginX := SPmx
    g.MarginY := 12
    DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 20, "Int*", 1, "UInt", 4)

    ; frames first, so they sit behind everything else
    SP.hlGrid := g.Add("Text", "x0 y0 w10 h10 BackgroundFFB000")
    SP.hlDrop := g.Add("Text", "x0 y0 w10 h10 Background3A96FF")
    SP.hlFocus := g.Add("Text", "x0 y0 w10 h10 BackgroundFFB000")

    ; ---- pins / recents row ----
    g.SetFont("s9 Bold cC8C8C8", "Segoe UI")
    SP.rowLabel := g.Add("Text", Format("x{} y{} w{} h{} Center +0x200 +0x100 +0x80 +Border Background303030"
        , SPmx, SProwY, SPlabW, SPch), "Pins")
    SP.rowLabel.OnEvent("Click", (*) => SPToggleRowMode())
    g.SetFont("s16 Norm cFFFFFF", "Segoe UI Symbol")
    Loop SPslots {
        i := A_Index
        t := g.Add("Text", Format("x{} y{} w{} h{} Center +0x200 +0x100 +0x80 +Border Background1E1E1E"
            , SPSlotX(i), SProwY, SPcw, SPch), "")
        SP.rowCells.Push(t)
        SP.rowKey.Push("")
        SP.rowMap[t.Hwnd] := i
    }
    g.SetFont("s11 Norm cFFFFFF", "Segoe MDL2 Assets")
    SP.close := g.Add("Text", Format("x{} y{} w{} h{} Center +0x200 +0x100 +0x80 +Border Background303030"
        , SPmx + SPgridW - SPcloseW, SProwY, SPcloseW, SPch), Chr(0xE711))
    SP.close.OnEvent("Click", SPClose)
    g.SetFont("s7 Norm c909090", "Segoe UI")
    Loop SPslots
        SP.rowNums.Push(g.Add("Text", Format("x{} y{} w{} h12 Center +0x80", SPSlotX(A_Index), SProwY + SPch + 4, SPcw), ""))
    g.Add("Text", Format("x{} y{} w{} h12 Center +0x80", SPmx, SProwY + SPch + 4, SPlabW), "Space")
    g.Add("Text", Format("x{} y{} w{} h12 Center +0x80", SPmx + SPgridW - SPcloseW, SProwY + SPch + 4, SPcloseW), "Esc")

    ; ---- search ----
    g.SetFont("s12 cFFFFFF", "Segoe UI")
    SP.edit := g.Add("Edit", Format("x{} y{} w{} h32 -E0x200 +Border Background2A2A2A", SPmx, SPsearchY, SPgridW), "")
    SP.edit.OnEvent("Change", SPOnChange)
    SendMessage(0x1501, 1, StrPtr("Type to search symbols..."), SP.edit.Hwnd)

    ; ---- results ----
    g.SetFont("s16 cFFFFFF", "Segoe UI Symbol")
    Loop SPPer {
        i := A_Index
        x := SPmx + Mod(i - 1, SPCols) * (SPcw + SPgap)
        y := SPgridTop + ((i - 1) // SPCols) * (SPch + SPgap)
        t := g.Add("Text", Format("x{} y{} w{} h{} Center +0x200 +0x100 +0x80 +Border Background303030"
            , x, y, SPcw, SPch), "")
        SP.cells.Push(t)
        SP.cellKey.Push("")
        SP.cellMap[t.Hwnd] := i
    }

    ; ---- scroll boxes: bottom left = up, bottom right = down (hidden unless there is more than one page) ----
    stripY := SPgridTop + SPRows * SPch + (SPRows - 1) * SPgap + 6
    g.SetFont("s10 Norm cFFFFFF", "Segoe MDL2 Assets")
    SP.up := g.Add("Text", Format("x{} y{} w{} h24 Center +0x200 +0x100 +0x80 +Border Background303030 Hidden"
        , SPmx, stripY, SPcw), Chr(0xE70E))
    SP.up.OnEvent("Click", (*) => (SPPage(-1), SPRefresh()))
    SP.down := g.Add("Text", Format("x{} y{} w{} h24 Center +0x200 +0x100 +0x80 +Border Background303030 Hidden"
        , SPmx + SPgridW - SPcw, stripY, SPcw), Chr(0xE70D))
    SP.down.OnEvent("Click", (*) => (SPPage(1), SPRefresh()))

    ; ---- preview ----
    py := stripY + 24 + 8
    g.SetFont("s26 cFFFFFF", "Segoe UI Symbol")
    SP.pvGlyph := g.Add("Text", Format("x{} y{} w72 h60 Center +0x200 +0x80 +Border Background2A2A2A", SPmx, py), "")
    g.SetFont("s12 Bold cFFFFFF", "Segoe UI")
    SP.pvName := g.Add("Text", Format("x{} y{} w{} h26 +0x200 +0x80", SPmx + 84, py + 4, SPgridW - 84), "")
    g.SetFont("s9 Norm cAAAAAA", "Segoe UI")
    SP.pvSub := g.Add("Text", Format("x{} y{} w{} h22 +0x200 +0x80", SPmx + 84, py + 34, SPgridW - 84), "")

    ; ---- categories ----
    cy := py + 70
    nC := SPCats.Length
    catW := (SPgridW - (nC - 1) * SPgap) // nC
    g.SetFont("s9 Bold cFFFFFF", "Segoe UI")
    for i, c in SPCats {
        b := g.Add("Text", Format("x{} y{} w{} h28 Center +0x200 +0x100 +0x80 +Border Background303030"
            , SPmx + (i - 1) * (catW + SPgap), cy, catW), c[2])
        b.OnEvent("Click", SPCatClick.Bind(c[1]))
        SP.cats.Push(b)
        SP.catKey.Push("")
    }

    ; ---- keyboard hints ----
    g.SetFont("s8 Norm c808080", "Segoe UI")
    hh := (SPgridW < 440) ? 78 : 60
    g.Add("Text", Format("x{} y{} w{} h{}", SPmx, cy + 28 + 12, SPgridW, hh)
        , "Type to search  ·  Enter inserts  ·  Shift+Enter inserts and stays open`n"
        . "Tab / Shift+Tab: pins · search · results · scroll · categories · close`n"
        . "Space (even in empty search): next category  ·  PgUp/PgDn scroll`n"
        . "Alt+P pin  ·  Alt+1-9 insert pin  ·  Ctrl+←/→ reorder  ·  Del unpin  ·  Esc close")

    g.OnEvent("Close", SPClose)
    SP.gui := g
    SPBuildView()
    SPRefresh()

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
    g.Show(Format("x{} y{}", Min(Max(mxp - gW // 2, mL), mR - gW), Min(Max(myp - gH // 2, mT), mB - gH)))
    try WinActivate "ahk_id " g.Hwnd
    SP.edit.Focus()
    SP.shown := A_TickCount
    SetTimer SPWatch, 150
}

; ======================================================================
;  SYMBOL DATA
;
;  One symbol per line:   glyph | name | search keywords | optional label shown in the cell
;    - A "== name" line starts a section. Whatever section a line sits under is its category,
;      so moving a line under another "==" heading moves it to that category.
;      Sections: symbols, arrows, money, math, accents, special.  (Everything also shows in "All".)
;    - Start a line with ;  to comment it out. It then disappears from every list.
;      (A lone ; can't be a symbol itself, and keywords can't contain ;)
;    - U+XXXX  = invisible characters (several allowed, space separated) instead of a visible glyph
;    - KEY:{keys}  = send keystrokes instead of pasting
;  Pins and recents for a symbol you remove or comment out are simply dropped.
; ======================================================================
SPAdd(cat, glyph, name, kw := "", disp := "") {
    key := "", text := "", id := ""
    if (SubStr(glyph, 1, 4) = "KEY:") {
        key := SubStr(glyph, 5)
        id := glyph
    } else if (SubStr(glyph, 1, 2) = "U+") {
        for part in StrSplit(glyph, " ") {
            c := Integer("0x" SubStr(part, 3))
            text .= Chr(c)
            id .= (id = "" ? "" : "-") Format("{:04X}", c)
        }
    } else {
        text := glyph
        for ch in StrSplit(glyph)
            id .= (id = "" ? "" : "-") Format("{:04X}", Ord(ch))
    }
    if (disp = "")
        disp := text
    extra := ""
    if (StrLen(text) = 1 && StrLower(text) != StrUpper(text))
        extra := (text == StrUpper(text)) ? " uppercase capital" : " lowercase small"
    if (cat = "accents")
        extra .= " accent letter"
    shown := (text != "" && RegExMatch(text, "^[^\s\x00-\x1F]")) ? " " text : ""
    e := {id: id, cat: cat, text: text, key: key, name: name, disp: disp
        , lname: StrLower(name), hay: StrLower(name " " kw extra " " disp shown)}
    SPAll.Push(e)
    SPById[id] := e
}

SPLoadData() {
    data := "
(Comments
== symbols
◇|Meta key symbol|meta / meh modifier
❖|Hyper key symbol|hyper modifier
—|Em dash|dash long
–|En dash|dash range
…|Ellipsis|dots
‘|Left single quote|curly apostrophe
’|Right single quote / apostrophe|curly apostrophe
“|Left double quote|curly quotes
”|Right double quote|curly quotes
«|Left guillemet|angle quotes french
»|Right guillemet|angle quotes french
„|Low double quote|german quotes
•|Bullet|dot list
·|Middle dot|interpunct
¶|Pilcrow (paragraph sign)|paragraph
§|Section sign|section
†|Dagger|obelus footnote
‡|Double dagger|footnote
©|Copyright|c
®|Registered|r
™|Trademark|tm
°|Degree|degrees temperature
′|Prime|feet minutes
″|Double prime|inches seconds
№|Numero|number no
✓|Check mark|tick yes done
✔|Heavy check mark|tick yes done
✗|Ballot X|no cross
✘|Heavy ballot X|no cross
★|Black star|favorite
☆|White star|favorite
♥|Heart|love
♡|White heart|love
☐|Empty checkbox|
☑|Checked box|
☒|Box with X|
●|Black circle|dot
○|White circle|
■|Black square|
□|White square|
◆|Black diamond|
♪|Music note|
♫|Music notes|
☀|Sun|
☁|Cloud|
☂|Umbrella|
☺|Smiley|happy face
⚠|Warning sign|caution
⚙|Gear|settings
✉|Envelope|mail email
☎|Telephone|phone
✂|Scissors|cut
⌘|Command key|mac
⌥|Option key|mac alt
⇧|Shift key|
⌫|Backspace key|delete erase
``|Backtick (grave accent)|grave accent backquote
~|Tilde|squiggle swung dash

== arrows
←|Left arrow|west back
→|Right arrow|east forward
↑|Up arrow|north
↓|Down arrow|south
↔|Left-right arrow|horizontal both
↕|Up-down arrow|vertical both
↖|Up-left arrow|northwest
↗|Up-right arrow|northeast
↘|Down-right arrow|southeast
↙|Down-left arrow|southwest
⇐|Double left arrow|implied by
⇒|Double right arrow|implies
⇑|Double up arrow|
⇓|Double down arrow|
⇔|Double left-right arrow|if and only if iff equivalent
⇕|Double up-down arrow|
⟵|Long left arrow|
⟶|Long right arrow|
⟷|Long left-right arrow|
➔|Heavy right arrow|
➜|Heavy round-tipped right arrow|
➡|Black right arrow|
⬅|Black left arrow|
⬆|Black up arrow|
⬇|Black down arrow|
➤|Right arrowhead|
↦|Maps to|
↤|Maps from|
↩|Left arrow with hook|return back
↪|Right arrow with hook|
↵|Return arrow|enter carriage
↶|Anticlockwise curved arrow|undo
↷|Clockwise curved arrow|redo
↺|Anticlockwise circle arrow|refresh rotate
↻|Clockwise circle arrow|reload rotate
⇄|Right over left arrows|swap exchange
⇆|Left over right arrows|swap exchange
⇅|Up and down arrows|swap sort
↰|Up then left arrow|
↱|Up then right arrow|
↲|Down then left arrow|
↳|Down then right arrow|indent
⤴|Arrow curving up|
⤵|Arrow curving down|
▲|Up triangle|
▼|Down triangle|
◀|Left triangle|
▶|Right triangle|

== money
€|Euro|eur
£|Pound sterling|gbp pound
¥|Yen / yuan|jpy cny
¢|Cent|
₹|Indian rupee|inr
₿|Bitcoin|btc
₩|Won|krw korea
₽|Ruble|rub russia
₫|Dong|vnd
₪|Shekel|ils israel
₺|Turkish lira|try
₴|Hryvnia|uah
₱|Peso|php
฿|Baht|thb
¤|Generic currency|
₡|Colon|

== math
±|Plus-minus|
×|Multiplication|times multiply
÷|Division|divide
≠|Not equal|
≈|Approximately equal|about
≤|Less than or equal|
≥|Greater than or equal|
∞|Infinity|
√|Square root|
∑|Summation|sum sigma
∏|Product|
π|Pi|
µ|Micro|mu
Ω|Omega / Ohm|
∆|Delta / change|triangle increment
∂|Partial derivative|
∫|Integral|
∈|Element of|
∉|Not element of|
∅|Empty set|
∀|For all|
∃|There exists|
∴|Therefore|
≡|Identical to|
∝|Proportional to|
∧|Logical and|
∨|Logical or|
¬|Not sign|
⊂|Subset|
⊃|Superset|
∩|Intersection|
∪|Union|
½|One half|fraction
⅓|One third|fraction
⅔|Two thirds|fraction
¼|One quarter|fraction
¾|Three quarters|fraction
⅛|One eighth|fraction
¹|Superscript 1|
²|Squared|superscript 2
³|Cubed|superscript 3
ⁿ|Superscript n|
₀|Subscript 0|
₁|Subscript 1|
₂|Subscript 2|
₃|Subscript 3|
‰|Per mille|

== accents
á|a acute|
é|e acute|
í|i acute|
ó|o acute|
ú|u acute|
ý|y acute|
ć|c acute|
ń|n acute|
ś|s acute|
ź|z acute|
Á|A acute|
É|E acute|
Í|I acute|
Ó|O acute|
Ú|U acute|
Ý|Y acute|
Ć|C acute|
Ń|N acute|
Ś|S acute|
Ź|Z acute|
à|a grave|backtick
è|e grave|backtick
ì|i grave|backtick
ò|o grave|backtick
ù|u grave|backtick
À|A grave|backtick
È|E grave|backtick
Ì|I grave|backtick
Ò|O grave|backtick
Ù|U grave|backtick
â|a circumflex|hat
ê|e circumflex|hat
î|i circumflex|hat
ô|o circumflex|hat
û|u circumflex|hat
Â|A circumflex|hat
Ê|E circumflex|hat
Î|I circumflex|hat
Ô|O circumflex|hat
Û|U circumflex|hat
ä|a umlaut|diaeresis dieresis
ë|e umlaut|diaeresis dieresis
ï|i umlaut|diaeresis dieresis
ö|o umlaut|diaeresis dieresis
ü|u umlaut|diaeresis dieresis
ÿ|y umlaut|diaeresis dieresis
Ä|A umlaut|diaeresis dieresis
Ë|E umlaut|diaeresis dieresis
Ï|I umlaut|diaeresis dieresis
Ö|O umlaut|diaeresis dieresis
Ü|U umlaut|diaeresis dieresis
Ÿ|Y umlaut|diaeresis dieresis
ã|a tilde|
ñ|n tilde|
õ|o tilde|
Ã|A tilde|
Ñ|N tilde|
Õ|O tilde|
å|a ring|angstrom
ů|u ring|
Å|A ring|angstrom
Ů|U ring|
ç|c cedilla|
ş|s cedilla|
Ç|C cedilla|
Ş|S cedilla|
č|c caron|hacek haček
š|s caron|hacek haček
ž|z caron|hacek haček
ě|e caron|hacek haček
ř|r caron|hacek haček
ň|n caron|hacek haček
ď|d caron|hacek haček
ť|t caron|hacek haček
Č|C caron|hacek haček
Š|S caron|hacek haček
Ž|Z caron|hacek haček
Ě|E caron|hacek haček
Ř|R caron|hacek haček
Ň|N caron|hacek haček
Ď|D caron|hacek haček
Ť|T caron|hacek haček
ā|a macron|bar
ē|e macron|bar
ī|i macron|bar
ō|o macron|bar
ū|u macron|bar
Ā|A macron|bar
Ē|E macron|bar
Ī|I macron|bar
Ō|O macron|bar
Ū|U macron|bar
ø|o stroke|slash
ł|l stroke|slash
đ|d stroke|slash
Ø|O stroke|slash
Ł|L stroke|slash
Đ|D stroke|slash
ą|a ogonek|
ę|e ogonek|
Ą|A ogonek|
Ę|E ogonek|
ă|a breve|
ğ|g breve|
Ă|A breve|
Ğ|G breve|
ż|z dot above|
Ż|Z dot above|
æ|ae ligature|ash
Æ|AE ligature (capital)|ash
œ|oe ligature|
Œ|OE ligature (capital)|
ß|Sharp s (eszett)|german double s
ð|Eth|icelandic
Ð|Eth (capital)|icelandic
þ|Thorn|icelandic
Þ|Thorn (capital)|icelandic
ı|Dotless i|turkish
İ|Capital I with dot|turkish
¿|Inverted question mark|spanish
¡|Inverted exclamation mark|spanish

== special
U+000A|Line feed (new line)|line break newline lf enter paragraph|LF
U+000D U+000A|Carriage return + line feed (CRLF)|line break newline windows crlf|CRLF
KEY:+{Enter}|Soft line break (Shift+Enter)|line break newline shift enter soft return word|⇧↵
U+0009|Tab character|tab indent|TAB
U+00A0|No-break space|nbsp non breaking space|NBSP
U+2002|En space|en space width|EN
U+2003|Em space|em space width|EM
U+2009|Thin space|thin space|THIN
U+200B|Zero-width space|zwsp invisible|ZWSP
U+200D|Zero-width joiner|zwj invisible|ZWJ
U+00AD|Soft hyphen|shy hyphen invisible|SHY
U+2028|Line separator|line break separator|LS
U+2029|Paragraph separator|paragraph break|PS
)"
    cat := "symbols"
    for line in StrSplit(data, "`n", "`r") {
        line := Trim(line)
        if (line = "")
            continue
        if (SubStr(line, 1, 2) = "==") {
            cat := StrLower(Trim(SubStr(line, 3)))
            continue
        }
        f := StrSplit(line, "|")
        SPAdd(cat, f[1], f.Has(2) ? f[2] : "", f.Has(3) ? f[3] : "", f.Has(4) ? f[4] : "")
    }
}