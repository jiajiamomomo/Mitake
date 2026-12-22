#Requires AutoHotkey v2.0
#SingleInstance Force
#Include ..\lib\utils.ahk
#Include ..\lib\window_control.ahk
#Include ..\lib\export.ahk

; 實機工具。請開啟並最大化「熱門排行」。Space 只比對圖檔，Enter 會實際匯出，
; 不會進行批次的 OUT 暫存、歸檔或 Excel 清理。Esc 結束工具。
DetectHiddenWindows(false)
CoordMode("Mouse", "Client")
CoordMode("Pixel", "Client")
CoordMode("ToolTip", "Screen")
SetTimer(ShowInfo, 100)

ShowInfo() {
    ; Client 原點屬於前景視窗，不能拿游標下方另一個 HWND 的標題解釋座標。
    try {
        hwnd := WinActive("A")
        title := WinGetTitle(hwnd)
        MouseGetPos(&mx, &my)
        ToolTip(Format("【匯出診斷】{1} (HWND {2})`nClient ({3}, {4})`n熱門排行視窗內 [Space] 比對  [Enter] 實際匯出`n[Esc] 結束"
            , title, hwnd, mx, my), 10, 10)
    }
}

; 限定熱門排行前景才攔截 Enter 與 Space，避免在其他程式打字時觸發匯出。
IsPopRankActive() {
    hwnd := FindMitakeWin(GetPopRankWinTitle())
    return hwnd && WinActive(hwnd)
}

#HotIf IsPopRankActive()
Space:: DiagnoseExport(false)
Enter:: DiagnoseExport(true)
#HotIf
$Esc:: ExitApp()

DiagnoseExport(clickButton) {
    SetTimer(ShowInfo, 0)
    ToolTip()
    try {
        if !ValidatePriRes()
            return
        res := GetRes()
        title := GetPopRankWinTitle()
        hwnd := FindMitakeWin(title)
        if !hwnd || !WinActive(hwnd) || WinGetMinMax(hwnd) != 1
            throw Error("請先將「熱門排行」切到前景並最大化。")
        MouseMove(10, 10, 0)
        Sleep(300)
        if !WinActive(hwnd)
            throw Error("前景視窗已改變，已停止診斷。")
        if clickButton {
            ok := ClickExportBtn(title, res)
            if WinActive(hwnd)
                MouseMove(10, 10, 0)
            ; 回傳值只代表送出點擊，仍需人工確認 OUT 的結果。
            MsgBox(ok ? "已點擊，請檢查 OUT 是否產生 CSV。" : "點擊失敗，詳見 logs\app.log。"
                , "點擊測試", ok ? "Iconi" : "Icon!")
            return
        }

        WinGetClientPos(, , &cw, &ch, hwnd)
        path := GetRootDir() "\assets\" res.str "\資料匯出.png"
        if !FileExist(path)
            throw Error("找不到圖檔 " path)
        coords := GetResCoords("ExportButton", 0, 0, res.str)
        info := Format("圖檔 {1}`n備援座標 ({2}, {3})`n", path, coords.x, coords.y)
        ; 正式匯出的容許度是 45。更高容許度只供判斷是否應重新截圖。
        matchedAt := 0
        for variation in [30, 45, 60, 80] {
            if !WinActive(hwnd)
                throw Error("前景視窗已改變，已停止比對。")
            found := ImageSearch(&fx, &fy, 0, 0, cw - 1, ch - 1, Format("*{1} {2}", variation, path))
            if found {
                matchedAt := variation
                GetImgSize(path, &w, &h)
                info .= Format("容許度 {1} 匹配成功，中心座標 ({2}, {3})", variation, fx + w // 2, fy + h // 2)
                break
            }
            info .= Format("容許度 {1} 未匹配`n", variation)
        }
        MsgBox(info, "資料匯出比對診斷", matchedAt && matchedAt <= 45 ? "Iconi" : "Icon!")
    } catch as err {
        MsgBox(err.Message, "診斷中止", "Icon!")
    } finally {
        SetTimer(ShowInfo, 100)
    }
}
