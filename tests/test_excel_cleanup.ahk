#Requires AutoHotkey v2.0
#Include ..\lib\utils.ahk
#Include ..\lib\window_control.ahk
#Include ..\lib\export.ahk
; 僅供實機驗證。--headless 只關閉結果彈窗，仍會啟動 Excel，請勿併入無頭測試。

/**
 * 尋找系統中的 Excel 執行檔完整路徑
 * @returns {String} 找到的 EXCEL.EXE 路徑，找不到則為空字串
 */
FindInstalledExcel() {
    candidates := [
        "C:\Program Files\Microsoft Office\root\Office16\EXCEL.EXE",
        "C:\Program Files (x86)\Microsoft Office\root\Office16\EXCEL.EXE",
        "C:\Program Files\Microsoft Office\Office16\EXCEL.EXE",
        "C:\Program Files (x86)\Microsoft Office\Office16\EXCEL.EXE",
        "C:\Program Files\Microsoft Office\Office15\EXCEL.EXE",
        "C:\Program Files (x86)\Microsoft Office\Office15\EXCEL.EXE"
    ]
    for p in candidates {
        if FileExist(p)
            return p
    }
    return ""
}

; 用 Run 傳回的 PID 限制每次清理。看不到該 PID 或視窗時，絕不能改用全部差集。
VerifyExcelCleanup(excelExe) {
    base := CaptureExcelBaseline()
    Run(Format('"{1}" /e', excelExe), , , &testPid)
    if (!testPid || base.pids.Has(testPid))
        throw Error("無法識別獨立的測試程序，未關閉任何 Excel。")

    FileAppend(Format("測試 PID {1}，保護 {2} 個 PID、{3} 個 HWND。`n"
        , testPid, base.pids.Count, base.hwnds.Count), "*", "UTF-8")
    ; 略過短暫的啟動畫面，等真正的活頁簿視窗出現。
    deadline := A_TickCount + 10000
    ready := false
    while (A_TickCount < deadline && !ready) {
        for w in FindNewExportExcelWindows(base, testPid) {
            if (w.pid != testPid || base.hwnds.Has(w.hwnd))
                throw Error("差集含非測試視窗，已停止清理。")
            try ready := WinGetClass(w.hwnd) == "XLMAIN"
            if ready
                break
        }
        if !ready
            Sleep(200)
    }
    if !ready
        throw Error("未偵測到測試 Excel 主視窗，請檢查 PID " testPid)

    found := false
    for pid in FindNewExportExcelProcesses(base) {
        if base.pids.Has(pid)
            throw Error("差集誤列受保護的 PID " pid)
        if (pid == testPid)
            found := true
    }
    if !found
        throw Error("新增程序清單中找不到測試 PID " testPid)

    result := CloseNewExportExcels(base, 3000, testPid)
    if (result.failed.Length || !result.closedWins || result.closedPids)
        throw Error("未能正常關閉測試視窗，請檢查 PID " testPid " 與 logs\app.log。")

    ; 視窗消失與程序退出有時間差。逾時視為失敗，避免強制終止導致下次安全模式詢問。
    deadline := A_TickCount + 5000
    while (ProcessExist(testPid) && A_TickCount < deadline)
        Sleep(100)
    if ProcessExist(testPid)
        throw Error("測試 PID " testPid " 仍在執行，已保留程序。")
    again := CloseNewExportExcels(base, 0, testPid)
    if (again.closedWins || again.closedPids || again.failed.Length)
        throw Error("重複清理時應無需再操作視窗或程序。")

    for pid in base.pids {
        if !ProcessExist(pid)
            throw Error("原有 PID " pid " 已消失，無法確認保護結果。")
    }
    for hwnd in base.hwnds {
        if !WinExist(hwnd)
            throw Error("原有 HWND " hwnd " 已消失，無法確認保護結果。")
    }
    return Format("測試 PID {1} 已退出，正常關閉 {2} 個視窗，既有 Excel 仍在執行。", testPid, result.closedWins)
}

; 退出碼 0 成功、1 失敗、3 找不到 Excel 而略過。略過不可當成驗證通過。
if (A_LineFile == A_ScriptFullPath)
    ExitApp(RunExcelCleanupLiveVerification())

RunExcelCleanupLiveVerification() {
    showDialog := true
    for arg in A_Args {
        if (arg = "/Headless" || arg = "--headless")
            showDialog := false
    }
    excelExe := FindInstalledExcel()
    if !excelExe {
        code := 3
        msg := "略過實機驗證，找不到 Excel 執行檔。"
    } else {
        try {
            msg := VerifyExcelCleanup(excelExe)
            code := 0
        } catch as err {
            msg := "實機驗證失敗，" err.Message
            code := 1
        }
    }
    FileAppend(msg "`n", "*", "UTF-8")
    if showDialog
        MsgBox(msg, "Excel 清理實機驗證", code ? "Icon!" : "Iconi")
    return code
}
