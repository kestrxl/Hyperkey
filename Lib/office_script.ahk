#Requires AutoHotkey v2.0
; ============================================================
; office_script.ahk
; Excel / Word / Outlook helpers: sheet jump, delete / add column, Outlook mail-calendar toggle.
; Included by Hyperkey.ahk (#Include). Functions only, no hotkeys: each one is called from Hyperkey.ahk.
; Uses globals and helpers that live in Hyperkey.ahk / Hyperkey_lib.ahk, so it is not meant to run on its own.
; ============================================================

ExcelSheetJump(last) {
    try {
        wb := ComObjActive("Excel.Application").ActiveWorkbook
        wb.Sheets.Item(last ? wb.Sheets.Count : 1).Activate()
    }
}

; ❖Backspace in Excel: delete the selected cells and shift the row left.
; With a whole row / column selected, Excel deletes it straight away (no dialog), so nothing more is sent.
ExcelDeleteLeft() {
    SendLifted("^-")
    if WinWait("ahk_class bosa_sdm_XL9", , 0.6) {
        Sleep 80
        SendEvent "!l{Enter}"            ; Shift cells left > OK
    }
}

; ❖\ : new column to the right (Excel: beside the active cell | Word: table column)
AddColumnRight() {
    if InExcel() {
        SendLifted("{Right}")
        Sleep 60
        SendLifted("^{Space}")
        Sleep 60
        SendLifted("^+=")
        Sleep 120
        SendLifted("+{Backspace}")
        return
    }
    ws := GetWordSel()
    if ws {
        inT := false
        try inT := ws.Information(12)
        if inT {
            ur := UndoBegin(ws)
            try ws.InsertColumnsRight()
            UndoEnd(ur)
        }
    }
}

; ◇] : delete the column (Excel: the active cell's column | Word: the table column)
DeleteColumn() {
    if InExcel() {
        SendLifted("^{Space}")
        Sleep 60
        SendLifted("^-")
        return
    }
    ws := GetWordSel()
    if ws {
        inT := false
        try inT := ws.Information(12)
        if inT {
            ur := UndoBegin(ws)
            try ws.Columns.Delete()
            UndoEnd(ur)
        }
    }
}

; ◇F11: open / focus Outlook; if it is already in front, flip between Mail and Calendar
OutlookToggle() {
    if !WinExist("ahk_exe OUTLOOK.EXE") {
        try Run "outlook.exe"
        return
    }
    if !InOutlook() {
        if (WinGetMinMax(WinExist("ahk_exe OUTLOOK.EXE")) = -1)
            WinRestore
        WinActivate
        return
    }
    try {
        ol := ComObjActive("Outlook.Application")
        if (ol.ActiveWindow().Class != 34)        ; only in the main window, not a message
            return
        if (ol.ActiveExplorer.CurrentFolder.DefaultItemType = 1)
            SendLifted("^1")                      ; on Calendar > Mail
        else
            SendLifted("^2")                      ; on Mail (or elsewhere) > Calendar
    }
}
