#Requires AutoHotkey v2.0
#Include ..\lib\utils.ahk
#Include ..\lib\window_control.ahk
#Include ..\lib\export.ahk
#Include helpers\assert.ahk

; 真實 Excel 只可讀取基準。差集用假資料，清理僅傳無效基準以驗證提前返回。
; 正常關閉、再次清理及既有視窗保護交由 test_excel_cleanup.ahk 實機驗證。
RunExcelTests() {
    FileAppend("Running Excel Tests...`n", "*")
    Assert.Run(Test_CaptureExcelBaseline, Test_FilterNewExportExcelWindows_Protection
        , Test_FilterNewExportExcelProcesses_Protection, Test_InvalidExcelBaseline, Test_IsExcelSafeModePrompt)
}

Test_CaptureExcelBaseline() {
    ; 機器可以沒有 Excel，基準仍必須提供兩個可查詢的 Map。
    base := CaptureExcelBaseline()
    Assert.AssertEquals("Map", Type(base.pids), "Excel PID 基準")
    Assert.AssertEquals("Map", Type(base.hwnds), "Excel HWND 基準")
}

Test_FilterNewExportExcelWindows_Protection() {
    ; 舊 PID 的新視窗和舊 HWND 的不同 PID 都應獨立受保護。
    base := {pids: Map(1001, true), hwnds: Map(11, true)}
    wins := [{hwnd: 11, pid: 2001}, {hwnd: 22, pid: 1001}, {hwnd: 33, pid: 2001}, {hwnd: 44, pid: 2002}]
    filtered := FilterNewExportExcelWindows(wins, base)
    Assert.AssertEquals(2, filtered.Length, "排除基準中的 PID 或 HWND")
    Assert.AssertEquals(33, filtered[1].hwnd, "保留新增視窗一")
    Assert.AssertEquals(44, filtered[2].hwnd, "保留新增視窗二")

    ; 實機驗證限定自己啟動的程序，未取得 PID 時不可擴大到其他 Excel。
    limited := FilterNewExportExcelWindows(wins, base, 2001)
    Assert.AssertTrue(limited.Length == 1 && limited[1].hwnd == 33, "只允許測試 PID 的新視窗")
    Assert.AssertEquals(0, FilterNewExportExcelWindows(wins, base, 1001).Length, "指定 PID 仍須遵守基準")
    Assert.AssertEquals(0, FilterNewExportExcelWindows([{hwnd: 55, pid: 0}], base, 0).Length, "PID 0 不具識別能力")
}

Test_FilterNewExportExcelProcesses_Protection() {
    base := {pids: Map(1001, true, 1002, true), hwnds: Map()}
    ; 工具可送 Array，實際的 Toolhelp 快照則是以 PID 為鍵的 Map。
    for current in [[1001, 1002, 3001, 3002], Map(1001, true, 3001, true, 3002, true)] {
        result := FilterNewExportExcelProcesses(current, base)
        Assert.AssertEquals(2, result.Length, Type(current) " 應只保留兩個新 PID")
        Assert.AssertTrue((result[1] == 3001 && result[2] == 3002) || (result[1] == 3002 && result[2] == 3001)
            , "不得保留既有 PID 或誤取 Map 的值")
    }
    Assert.AssertEquals(0, FilterNewExportExcelProcesses([3001], "").Length, "無效基準不可選取 PID")
}

Test_InvalidExcelBaseline() {
    ; 不得傳一對空 Map，因為那代表所有現存 Excel 都是新開的。
    for base in ["", {}, {pids: Map()}, {hwnds: Map()}] {
        wins := FilterNewExportExcelWindows([{hwnd: 1, pid: 2}], base)
        Assert.AssertEquals(0, wins.Length, "基準不完整時不選取視窗")
        result := CloseNewExportExcels(base, 0, 0)
        Assert.AssertTrue(!result.closedWins && !result.closedPids && !result.failed.Length, "無效基準應安全返回")
    }
}

Test_IsExcelSafeModePrompt() {
    zh := "Excel 上次無法啟動。安全模式可協助您疑難排解問題。"
    en := "Excel couldn't start last time. Do you want to start in SAFE MODE?"
    ; 視窗類別和訊息關鍵字要分開測，避免其中一個條件失效卻仍通過。
    for msg in [zh, en] {
        Assert.AssertTrue(IsExcelSafeModePrompt("#32770", msg), "應辨識修復詢問 " msg)
        Assert.AssertTrue(!IsExcelSafeModePrompt("XLMAIN", msg), "不可對活頁簿執行取消")
    }
    for msg in ["安全模式", "上次無法啟動", "safe mode", "start last time", "是否儲存變更？"]
        Assert.AssertTrue(!IsExcelSafeModePrompt("#32770", msg), "不可取消其他對話框 " msg)
}
