#Requires AutoHotkey v2.0
; ============================================================
; gesture_script.ahk
; Tick() timer: sticky Ctrl release, mouse move gestures (300 px) and browser flicks (50-250 px then release Caps).
; Included by Hyperkey.ahk (#Include). Functions only, no hotkeys: each one is called from Hyperkey.ahk.
; Uses globals and helpers that live in Hyperkey.ahk / Hyperkey_lib.ahk, so it is not meant to run on its own.
; ============================================================

; ---------- timer: sticky Ctrl release + mouse move / flick gestures ----------
; Mouse move  = hold ◇ (or ❖) and move 300 px over a window (window controls)
; Mouse flick = hold ◇, move 50-250 px, then RELEASE Caps, in a browser (back / forward / top / next heading)
; Each of the 4 directions has its own config line (MoveUp ... FlickRight), so each can be switched off separately.
Tick() {
    global Meta
    static held := false, done := false, sx := 0, sy := 0, t0 := 0, tgt := 0, prevBtn := false, shWas := false

    if !Active() {
        if CtrlSticky
            ReleaseSticky()
        held := false
        return
    }

    if (Meta && !GetKeyState("CapsLock", "P"))
        Meta := false

    anyBtn := AnyMouseBtn()

    if (CtrlSticky && prevBtn && !anyBtn)
        ReleaseSticky()
    prevBtn := anyBtn

    isHeld := Meta
    if (isHeld && !held) {
        held := true
        done := false
        shWas := false
        MouseGetPos(&sx, &sy, &tgt)
        t0 := A_TickCount
        return
    }
    if !isHeld {
        if held {
            held := false
            ; mouse flick (browser): ◇ + move 50-250 px, then release Caps
            if (!done && !shWas && InBrowser()) {
                MouseGetPos(&x, &y)
                dx := x - sx
                dy := y - sy
                horiz := Abs(dx) > Abs(dy)
                dist := horiz ? Abs(dx) : Abs(dy)
                if (dist >= SmallGestureMin && dist <= SmallGestureMax) {
                    dn := horiz ? (dx < 0 ? "left" : "right") : (dy < 0 ? "up" : "down")
                    if KeyOn("flick" dn "|m") {
                        if (dn = "left") {
                            SendLifted("!{Left}")
                            PleasantBeep()
                        } else if (dn = "right") {
                            SendLifted("!{Right}")
                            PleasantBeep()
                        } else if (dn = "up") {
                            SendLifted("^{Home}")
                            PleasantBeep()
                        } else {
                            SetTimer () => HeadingJump(1), -10     ; next off-screen heading
                        }
                    }
                }
            }
        }
        return
    }
    shWas := ShiftOn() || shWas
    if done
        return
    if (anyBtn || (A_ThisHotkey != "" && !InStr(A_ThisHotkey, "CapsLock") && A_TickCount - A_TimeSinceThisHotkey >= t0)) {
        done := true
        return
    }
    MouseGetPos(&x, &y)
    dx := x - sx
    dy := y - sy
    horiz := Abs(dx) > Abs(dy)
    dist := horiz ? Abs(dx) : Abs(dy)
    if (dist < GestureDist)
        return
    done := true
    sh := ShiftOn()
    dn := horiz ? (dx < 0 ? "left" : "right") : (dy < 0 ? "up" : "down")
    if !KeyOn("move" dn "|" (sh ? "h" : "m"))
        return
    PleasantBeep()
    h := (tgt && !IsShellWin(tgt)) ? tgt : WinExist("A")
    if !horiz {
        if (dy < 0) {
            if sh
                RestoreAllMinimized()
            else if h
                WinMaximize h
        } else {
            if sh
                MinimizeOthers(h)
            else if h
                WinMinimize h
        }
    } else {
        SnapWin(h, dx < 0 ? "Left" : "Right", sh)
    }
}
