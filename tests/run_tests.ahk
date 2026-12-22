#Requires AutoHotkey v2.0
#Warn All, StdOut
#SingleInstance Off
#NoTrayIcon

; 僅載入無頭案例。實機工具有頂層程式與全域熱鍵，不可直接 #Include。
#Include helpers\assert.ahk
#Include helpers\workspace.ahk
#Include test_utils.ahk
#Include test_window_control.ahk
#Include test_csv.ahk
#Include test_excel.ahk
#Include test_export.ahk
#Include test_rank_args.ahk

FileAppend("Starting AutoHotkey Unit Test Runner`n", "*")
try {
    TestWorkspace.Start()
    RunUtilsTests()
    RunWindowControlTests()
    RunCsvTests()
    RunExcelTests()
    RunExportTests()
    RunRankArgsTests()
} catch as runnerError {
    Assert.FailError(runnerError)
} finally {
    try TestWorkspace.Clean()
    catch as cleanupError
        Assert.FailError(cleanupError)
}

; 圖檔尺寸測試會建立隱藏 Gui，必須明確結束程序，讓 CLI 取得退出碼。
ExitApp(Assert.Summary() ? 0 : 1)
