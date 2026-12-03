#Requires AutoHotkey v2.0
; ============================================================
; EXAMPLE ADDENDUM  (ignored by Hyperkey because the name starts with an underscore)
; To try it: copy this file, rename the copy to  Meta_Q.ahk  (so it belongs to Meta + Q), then reload Hyperkey.
; Easier: open the help (Meta + /), press Modify, select the spare Meta Q row, press "Add code".
;
; DESCRIPTION: Types today's date and a dash (Notepad only)
;
; Meta_Q.ahk = hold Caps Lock, press Q.  The function name MUST be  Add_Meta_Q  (Add_ + Meta/Hyper + _ + key name).
; ============================================================

Add_Meta_Q() {
    ; Types today's date followed by the selected text's first line, only in Notepad; elsewhere shows a tip.
    if !InNotepad() {
        HkTip("Meta+Q only does something in Notepad", 1500)
        return
    }
    TypeText(FormatTime(, "yyyy-MM-dd") " - ")
    PleasantBeep()
}
