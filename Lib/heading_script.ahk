; ============================================================
; heading_script.ahk  -  jump to the next / previous OFF-SCREEN heading in a browser
; Needs UIA.ahk and UIA_Browser.ahk in this same Lib folder.
; Called from Hyperkey.ahk: HeadingJump(1) = next, HeadingJump(-1) = previous.
; ============================================================
#Include <UIA>
#Include <UIA_Browser>

; Safe read of an element's on-screen rectangle. Returns "" if it has none.
HdRect(el) {
    try {
        r := el.Location
        if (r.w > 0 && r.h > 0)
            return r
    }
    return ""
}

HeadingJump(dir) {
    static lastIdx := 0
    t0 := A_TickCount

    try {
        br := UIA_Browser("A")
        doc := br.GetCurrentDocumentElement()
        dr := doc.Location
    } catch as e {
        HkTip("Could not read the page: " e.Message, 3000)
        return
    }
    top := dr.y
    bottom := dr.y + dr.h

    HkTip("Looking for headings...", 800)
    try heads := doc.FindElements({LocalizedType: "heading"})
    catch {
        heads := []
    }
    if !heads.Length {
        HkTip("No headings found. Try chrome://accessibility > Native accessibility API support.", 3500)
        return
    }

    ; which headings are on screen right now? (top edge inside the page area)
    firstVis := 0
    lastVis := 0
    firstBelow := 0
    lastAbove := 0
    for i, h in heads {
        r := HdRect(h)
        if (r = "")
            continue
        if (r.y >= top - 2 && r.y < bottom - 4) {
            if !firstVis
                firstVis := i
            lastVis := i
        } else if (r.y >= bottom - 4) {
            if !firstBelow
                firstBelow := i
        } else {
            lastAbove := i
        }
    }

    target := 0
    if firstVis {
        target := (dir > 0) ? lastVis + 1 : firstVis - 1     ; skip everything already visible
    } else if (dir > 0 && firstBelow) {
        target := firstBelow
    } else if (dir < 0 && lastAbove) {
        target := lastAbove
    } else if (lastIdx >= 1 && lastIdx <= heads.Length) {
        target := lastIdx + dir
    } else {
        target := (dir > 0) ? 1 : heads.Length
    }

    if (target < 1 || target > heads.Length) {
        if (dir > 0) {
            Send "^{End}"
            HkTip("No more headings: end of page", 1200)
        } else {
            Send "^{Home}"
            HkTip("No earlier heading: top of page", 1200)
        }
        lastIdx := 0
        return
    }

    el := heads[target]
    try el.ScrollIntoView()
    Sleep 80

    lastIdx := target
    name := ""
    try name := el.Name
    HkTip(target "/" heads.Length "  " name "   (" (A_TickCount - t0) " ms)", 1800)
}