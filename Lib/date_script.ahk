#Requires AutoHotkey v2.0
#SingleInstance Force

^!d:: ShowDatePicker()          ; test hotkey. In the main script, Meta+D calls ShowDatePicker() (a second press confirms)

global DP := {gui: "", cells: [], dates: [], idx: 1, fmt: 1, shift: 0, hl: "", preview: "", tip: "", up: "", arrow: ""
    , prevWin: 0, cw: 68, ch: 30, gap: 8, mx: 16, gridTop: 0, arrowY: 0}
global DPFormats := ["yyyy/MM/dd", "MMMM d, yyyy", "dddd, MMMM d", "MMM-d", "yyyy-MM-dd"]

DPActive(*) => IsObject(DP.gui) && WinActive("ahk_id " DP.gui.Hwnd)

DPSetupKeys() {
    static done := false
    if done
        return
    done := true
    HotIf DPActive
    for k in ["Tab", "+Tab", "Left", "Right", "Up", "Down", "PgUp", "PgDn", "Enter", "+Enter", "NumpadEnter", "Space"]
        Hotkey k, DPKey.Bind(k)
    Hotkey "~LAlt Up", DPCycleFormat
    Hotkey "~RAlt Up", DPCycleFormat
    HotIf
}

; Selection index: 1-25 = dates, 26 = the up arrow, 27 = the down arrow.
DPKey(k, *) {
    switch k {
        case "Tab", "Right":
            DP.idx := (DP.idx >= 27) ? 1 : DP.idx + 1
        case "+Tab", "Left":
            DP.idx := (DP.idx <= 1) ? 27 : DP.idx - 1
        case "Down":
            if (DP.idx >= 21 && DP.idx <= 25)
                DP.idx := (DP.idx <= 23) ? 26 : 27
            else if (DP.idx < 21)
                DP.idx += 5
        case "Up":
            if (DP.idx = 26)
                DP.idx := 21
            else if (DP.idx = 27)
                DP.idx := 25
            else if (DP.idx > 5)
                DP.idx -= 5
        case "PgUp":
            DP.shift -= 4                  ; 4 weeks back (grid shows 5, so one week stays visible)
        case "PgDn":
            DP.shift += 4
        case "+Enter":
            if (DP.idx = 26)
                DP.shift += 5
            else if (DP.idx = 27)
                DP.shift -= 5
            else
                return DPPick()
        default:
            if (DP.idx = 26)
                DP.shift -= 5
            else if (DP.idx = 27)
                DP.shift += 5
            else
                return DPPick()
    }
    DPRefresh()
}

DPTodayIdx() => (A_WDay = 1 || A_WDay = 7) ? 16 : 10 + (A_WDay - 1)

DPCycleFormat(*) {
    DP.fmt := (DP.fmt >= DPFormats.Length) ? 1 : DP.fmt + 1
    DPRefresh()
}

; "2 weeks 3 days from now", or past a month: "134 weeks 6 days ago (2y 7m 1w 4d)"
DPDistance(d) {
    today := SubStr(A_Now, 1, 8)
    n := DateDiff(d, today, "Days")
    if (n = 0)
        return "today"
    if (n = 1)
        return "tomorrow"
    if (n = -1)
        return "yesterday"
    a := Abs(n)
    w := a // 7
    r := Mod(a, 7)
    s := ""
    if w
        s := w " week" (w = 1 ? "" : "s")
    if r
        s .= (s = "" ? "" : " ") r " day" (r = 1 ? "" : "s")
    suffix := (n > 0 ? " from now" : " ago")
    out := s suffix
    cal := (n > 0) ? DPCalendarSpan(today, d) : DPCalendarSpan(d, today)
    if (cal != "")
        out .= " (" cal ")"
    return out
}

; years, months, weeks and days between two YYYYMMDD dates (a earlier than b), using real calendar months.
; "" if under one month.
DPCalendarSpan(a, b) {
    ay := Integer(SubStr(a, 1, 4)), am := Integer(SubStr(a, 5, 2)), ad := Integer(SubStr(a, 7, 2))
    by := Integer(SubStr(b, 1, 4)), bm := Integer(SubStr(b, 5, 2)), bd := Integer(SubStr(b, 7, 2))
    y := by - ay
    m := bm - am
    dd := bd - ad
    if (dd < 0) {
        m -= 1
        pm := bm - 1
        py := by
        if (pm < 1) {
            pm := 12
            py -= 1
        }
        dd += DPDaysIn(py, pm)
    }
    if (m < 0) {
        y -= 1
        m += 12
    }
    if (y = 0 && m = 0)
        return ""
    out := ""
    if y
        out .= y "y "
    if m
        out .= m "m "
    wk := dd // 7
    dy := Mod(dd, 7)
    if wk
        out .= wk "w "
    if dy
        out .= dy "d "
    return Trim(out)
}

DPDaysIn(y, m) {
    ny := y
    nm := m + 1
    if (nm > 12) {
        nm := 1
        ny += 1
    }
    return Integer(FormatTime(DateAdd(Format("{:04}{:02}01", ny, nm), -1, "Days"), "d"))
}

DPRefresh() {
    today := SubStr(A_Now, 1, 8)
    off := (A_WDay = 1) ? -6 : (2 - A_WDay)
    start := DateAdd(today, off - 14 + 7 * DP.shift, "Days")
    Loop 25 {
        i := A_Index
        d := SubStr(DateAdd(start, ((i - 1) // 5) * 7 + Mod(i - 1, 5), "Days"), 1, 8)
        DP.dates[i] := d
        t := DP.cells[i]
        t.Text := FormatTime(d, "MMM dd")
        if (d < today) {
            bg := "303030", fg := "A0A0A0"
        } else if (d = today) {
            bg := "1E62D0", fg := "FFFFFF"
        } else {
            bg := "141414", fg := "FFFFFF"
        }
        t.Opt("Background" bg)
        t.SetFont("c" fg)
        t.Redraw()
    }
    ; re-apply the symbol font and glyphs every time, so a repaint can't change them

    DP.up.SetFont("s11 Norm cFFFFFF", "Segoe MDL2 Assets")
    DP.up.Text := Chr(0xE70E)
    DP.arrow.SetFont("s11 Norm cFFFFFF", "Segoe MDL2 Assets")
    DP.arrow.Text := Chr(0xE70D)
    ; amber frame behind the selection; arrows show nothing in the preview
    if (DP.idx >= 26) {
        ctl := (DP.idx = 26) ? DP.up : DP.arrow
        ctl.GetPos(&ax, &ay, &aw, &ah)
        DP.hl.Move(ax - 4, ay - 4, aw + 8, ah + 8)
        DP.preview.Text := ""
        DP.tip.Text := ""
        return
    }
    x := DP.mx + Mod(DP.idx - 1, 5) * (DP.cw + DP.gap)
    y := DP.gridTop + ((DP.idx - 1) // 5) * (DP.ch + DP.gap)
    DP.hl.Move(x - 4, y - 4, DP.cw + 8, DP.ch + 8)
    sel := DP.dates[DP.idx]
    DP.preview.Text := FormatTime(sel, DPFormats[DP.fmt])
    DP.tip.Text := DPDistance(sel)
}

; dir = -1 (up arrow, earlier weeks) or 1 (down arrow, later weeks); Shift reverses
DPArrowClick(dir, *) {
    DP.idx := (dir < 0) ? 26 : 27
    DP.shift += dir * (GetKeyState("Shift", "P") ? -5 : 5)
    DPRefresh()
}

DPCellClick(i, *) {
    DP.idx := i
    DPPick()
}

DPPick() {
    if (DP.idx > 25)
        return                              ; an arrow is selected: nothing to insert
    text := FormatTime(DP.dates[DP.idx], DPFormats[DP.fmt])
    prev := DP.prevWin
    try DP.gui.Destroy()
    DP.gui := ""
    saved := ClipboardAll()
    A_Clipboard := text
    ClipWait 1
    if (prev && WinExist("ahk_id " prev)) {
        WinActivate "ahk_id " prev
        WinWaitActive "ahk_id " prev, , 1
    }
    Sleep 80
    SendEvent "^v"
    Sleep 300
    A_Clipboard := saved
}

ShowDatePicker() {
    DPSetupKeys()
    ; pressed again while the picker is open and active: confirm the selected date
    if (IsObject(DP.gui) && DPActive()) {
        DPPick()
        return
    }
    if IsObject(DP.gui)
        try DP.gui.Destroy()
    DP.prevWin := WinExist("A")
    DP.shift := 0                          ; DP.fmt is kept: the last format used is remembered
    DP.idx := DPTodayIdx()
    DP.cells := []
    DP.dates := []
    Loop 25
        DP.dates.Push("")

    cw := DP.cw, ch := DP.ch, gap := DP.gap, mx := DP.mx
    gridW := 5 * cw + 4 * gap

    g := Gui("+AlwaysOnTop -MinimizeBox +ToolWindow", "Date Chooser")
    g.BackColor := "1E1E1E"
    g.MarginX := mx
    g.MarginY := 12
    DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 20, "Int*", 1, "UInt", 4)

    ; preview of exactly what will be pasted (click it, or tap Alt, to change the format)
    g.SetFont("s15 Bold cFFFFFF", "Segoe UI")
    DP.preview := g.Add("Text", Format("x{} y12 w{} h42 Center +0x200 +0x100 +Border Background2A2A2A", mx, gridW), "")
    DP.preview.OnEvent("Click", DPCycleFormat)

    ; how far away the selected date is
    g.SetFont("s9 Norm cAAAAAA", "Segoe UI")
    DP.tip := g.Add("Text", Format("x{} y58 w{} h20 Center +0x200", mx, gridW), "")

    g.SetFont("s8 Bold cAAAAAA", "Segoe UI")
    for i, name in ["Mon", "Tue", "Wed", "Thu", "Fri"]
        g.Add("Text", Format("x{} y88 w{} h18 Center", mx + (i - 1) * (cw + gap), cw), name)

    DP.gridTop := 114
    DP.hl := g.Add("Text", "x0 y0 w10 h10 BackgroundFFB000")     ; behind the cells

    g.SetFont("s9 Norm cFFFFFF", "Segoe UI")
    Loop 25 {
        i := A_Index
        x := mx + Mod(i - 1, 5) * (cw + gap)
        y := DP.gridTop + ((i - 1) // 5) * (ch + gap)
        t := g.Add("Text", Format("x{} y{} w{} h{} Center +0x200 +0x100 +Border Background303030", x, y, cw, ch), "")
        t.OnEvent("Click", DPCellClick.Bind(i))
        DP.cells.Push(t)
    }

    ; up arrow (bottom left) and down arrow (bottom right): last stops in the tab order
    g.SetFont("s11 cFFFFFF", "Segoe MDL2 Assets")
    ay := DP.gridTop + 5 * ch + 4 * gap + 12
    DP.up := g.Add("Text", Format("x{} y{} w44 h24 Center +0x200 +0x100 +Border Background2A2A2A"
        , mx, ay), Chr(0xE70E))
    DP.up.OnEvent("Click", DPArrowClick.Bind(-1))
    DP.arrow := g.Add("Text", Format("x{} y{} w44 h24 Center +0x200 +0x100 +Border Background2A2A2A"
        , mx + gridW - 44, ay), Chr(0xE70D))
    DP.arrow.OnEvent("Click", DPArrowClick.Bind(1))

    g.OnEvent("Escape", (*) => (g.Destroy(), DP.gui := ""))
    g.OnEvent("Close", (*) => (DP.gui := ""))
    DP.gui := g
    DPRefresh()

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
}