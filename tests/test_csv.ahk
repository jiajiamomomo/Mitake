#Requires AutoHotkey v2.0
#Include ..\lib\utils.ahk
#Include ..\lib\window_control.ahk
#Include ..\lib\export.ahk
#Include helpers\assert.ahk
#Include helpers\workspace.ahk

; 所有路徑均來自 NewTmpDir。StageExistingCsvs 必須明傳備份根目錄，
; 否則會寫入真的 logs\out-backups。不得使用設定中的三竹 OUT。
RunCsvTests() {
    FileAppend("Running CSV Tests...`n", "*")
    Assert.Run(Test_FindNewCsv, Test_CsvSnapshotDetectsSameSecondOverwrite
        , Test_WaitNewCsv, Test_WaitNewCsv_DelayedWrite, Test_WaitNewCsv_FileSharing
        , Test_CsvStagingAvoidsExistingNameConflict, Test_CsvStageRestore
        , Test_CsvStageRollback, Test_CopyToDateDir)
}

; 用覆寫模擬三竹重用同名檔。時間可獨立指定，不依賴檔案列舉順序或系統時鐘。
MakeFile(path, content := "a,b`n1,2`n", modified := "", created := "") {
    stream := FileOpen(path, "w", "UTF-8")
    try stream.Write(content)
    finally stream.Close()
    if (modified != "")
        FileSetTime(modified, path, "M")
    if (created != "")
        FileSetTime(created, path, "C")
}

Test_FindNewCsv() {
    ; 舊工具使用時間門檻，等於門檻也要接受。先比修改時間，同秒才比建立時間。
    dir := NewTmpDir("find")
    early := "20250110120000", since := "20250110120100", late := "20250110120200"
    Assert.AssertEquals("", FindNewCsv(dir "\missing", since), "不存在的目錄")
    MakeFile(dir "\old.csv", "old", early)
    MakeFile(dir "\new.txt", "ignore", late)
    Assert.AssertEquals("", FindNewCsv(dir, since), "略過舊 CSV 及其他副檔名")
    MakeFile(dir "\a.csv", "a", since, early)
    Assert.AssertEquals(dir "\a.csv", FindNewCsv(dir, since), "修改時間等於門檻")
    MakeFile(dir "\z.csv", "z", since, since)
    Assert.AssertEquals(dir "\z.csv", FindNewCsv(dir, since), "同秒時選較晚建立者")
    MakeFile(dir "\b.csv", "b", late, early)
    Assert.AssertEquals(dir "\b.csv", FindNewCsv(dir, since), "優先選最後修改的 CSV")
}

Test_CsvSnapshotDetectsSameSecondOverwrite() {
    ; 新舊內容刻意等長，時間也相同。只比較路徑、時間或大小都會漏掉這筆匯出。
    dir := NewTmpDir("snapshot")
    path := dir "\Same.csv", t := "20250110120000"
    MakeFile(path, "old", t)
    MakeFile(dir "\ignore.txt")
    baseline := CaptureCsvState(dir)
    Assert.AssertEquals(1, baseline.Count, "快照只包含 CSV")
    Assert.AssertTrue(baseline.Has(dir "\same.CSV"), "Windows 檔名忽略大小寫")
    Assert.AssertEquals("", FindNewCsv(dir, baseline), "未變動的舊檔不能算作新匯出")
    MakeFile(path, "new", t)
    Assert.AssertEquals(path, FindNewCsv(dir, baseline), "同名等長覆寫仍應辨識")
    Assert.AssertEquals(path, WaitNewCsv(dir, baseline, 1000, 10), "覆寫後的穩定檔案")
    baseline := CaptureCsvState(dir)
    MakeFile(dir "\新檔.CSV", "new", t)
    Assert.AssertEquals(dir "\新檔.CSV", FindNewCsv(dir, baseline), "同秒新增檔案")
}

Test_WaitNewCsv() {
    dir := NewTmpDir("poll")
    path := dir "\匯出.csv"
    baseline := CaptureCsvState(dir)
    Assert.AssertEquals("", WaitNewCsv(dir, baseline, 30, 10), "沒有新檔時應逾時")
    MakeFile(path)
    ; 0 ms 只允許第一次檢查，不能用一次可讀取就認定寫入完成。
    Assert.AssertEquals("", WaitNewCsv(dir, baseline, 0, 10), "必須取得兩次一致簽章")
    Assert.AssertEquals(path, WaitNewCsv(dir, baseline, 1000, 10), "兩次一致後可讀取")
    Assert.AssertEquals("", WaitNewCsv(dir, CaptureCsvState(dir), 30, 10), "快照未變更應逾時")
    try {
        ExportRunState.CancelRequested := true
        Assert.AssertEquals("", WaitNewCsv(dir, baseline, 1000, 10), "取消優先於已就緒檔案")
    } finally {
        ExportRunState.CancelRequested := false
    }
}

Test_WaitNewCsv_DelayedWrite() {
    ; 首次掃描沒有檔案。一次性計時器模擬三竹稍後才寫完，舊工具的時間門檻也須可用。
    dir := NewTmpDir("delayed")
    path := dir "\delayed.csv"
    since := "20250110120000"
    writeLater := MakeFile.Bind(path, "delayed", since)
    SetTimer(writeLater, -30)
    try {
        Assert.AssertEquals(path, WaitNewCsv(dir, since, 1500, 10), "首次未命中時應繼續輪詢")
    } finally {
        SetTimer(writeLater, 0)
    }
}

Test_WaitNewCsv_FileSharing() {
    ; 模擬 Excel 的唯讀共享及寫入者的獨佔鎖，無需啟動 Excel。
    dir := NewTmpDir("sharing")
    path := dir "\shared.csv"
    MakeFile(path)
    for mode, readable in Map("r -w -d", true, "r -rwd", false) {
        handle := FileOpen(path, mode)
        try {
            Assert.AssertEquals(readable, IsFileReady(path), mode " 可讀性")
            Assert.AssertEquals(readable ? path : "", WaitNewCsv(dir, Map(), readable ? 1000 : 30, 10), mode " 輪詢")
        } finally {
            handle.Close()
        }
    }
}

Test_CsvStagingAvoidsExistingNameConflict() {
    dir := NewTmpDir("out")
    DirCreate(dir "\sub")
    MakeFile(dir "\sub\nested.csv")
    MakeFile(dir "\note.txt")
    MakeFile(dir "\same.csv", "old-same")
    MakeFile(dir "\unrelated.csv", "keep-me")

    state := StageExistingCsvs(dir, "熱門排行", NewTmpDir("backup"))
    Assert.AssertEquals(2, state.names.Length, "僅暫存頂層 CSV")
    Assert.AssertTrue(!FileExist(dir "\same.csv") && FileExist(state.stageDir "\same.csv"), "舊 CSV 應移入備份")
    Assert.AssertTrue(FileExist(dir "\note.txt") && FileExist(dir "\sub\nested.csv"), "不移動文字檔或子目錄內容")

    MakeFile(dir "\same.csv", "new-same")
    Assert.AssertEquals(1, FinalizeCsvStage(state), "同名舊檔計入衝突")
    Assert.AssertEquals("new-same", FileRead(dir "\same.csv"), "OUT 保留新版")
    Assert.AssertEquals("old-same", FileRead(state.stageDir "\same.csv"), "備份保留舊版內容")
    Assert.AssertEquals("keep-me", FileRead(dir "\unrelated.csv"), "未取代的 CSV 原樣恢復")
}

Test_CsvStageRestore() {
    dir := NewTmpDir("restore"), backup := NewTmpDir("backup")
    for path in [dir "\missing", dir] {
        state := StageExistingCsvs(path, "盤後排行", backup)
        Assert.AssertEquals("", state.stageDir, "空目錄或目錄不存在時不建立備份")
        Assert.AssertEquals(0, FinalizeCsvStage(state), "空暫存無須復原")
    }
    ; 模擬按 Esc 時未產生任何新檔的收尾路徑。
    MakeFile(dir "\舊檔.csv", "原始資料")
    state := StageExistingCsvs(dir, "盤後排行", backup)
    Assert.AssertEquals(0, FinalizeCsvStage(state), "無同名衝突")
    Assert.AssertEquals("原始資料", FileRead(dir "\舊檔.csv"), "中止後舊檔仍存在")
    Assert.AssertTrue(!DirExist(state.stageDir), "復原後清除空備份目錄")
    Assert.AssertEquals(0, FinalizeCsvStage(state), "再次清理不應報錯")
}

Test_CsvStageRollback() {
    ; 禁止其中一個檔案被移動。無論哪個檔案先被列舉，失敗後兩者都必須留在 OUT。
    dir := NewTmpDir("rollback"), backup := NewTmpDir("backup")
    MakeFile(dir "\a.csv", "a")
    MakeFile(dir "\z.csv", "z")
    lock := FileOpen(dir "\z.csv", "r -d")
    failed := false
    try StageExistingCsvs(dir, "盤後排行", backup)
    catch as err
        failed := InStr(err.Message, "暫存既有 CSV 失敗")
    finally
        lock.Close()
    Assert.AssertTrue(failed, "檔案被鎖定時不得繼續批次")
    for name in ["a", "z"]
        Assert.AssertEquals(name, FileRead(dir "\" name ".csv"), "暫存失敗後保留 " name)
    Assert.AssertTrue(!FileExist(backup "\*"), "回復後不應殘留空批次目錄")
}

Test_CopyToDateDir() {
    srcDir := NewTmpDir("src"), root := NewTmpDir("dst")
    src := srcDir "\熱門排行_成交量.csv"
    MakeFile(src, "v1")
    dst := CopyToDateDir(src, root, "20261007")
    Assert.AssertEquals(root "\20261007\熱門排行_成交量.csv", dst, "歸檔路徑")
    Assert.AssertEquals("v1", FileRead(dst), "建立日期目錄並複製")
    Assert.AssertTrue(FileExist(src), "複製後保留 OUT 來源")
    MakeFile(src, "v2")
    CopyToDateDir(src, root, "20261007")
    Assert.AssertEquals("v2", FileRead(dst), "同日同名覆寫")
    Assert.AssertEquals("", CopyToDateDir(srcDir "\missing.csv", root, "20261007"), "來源不存在")
    ; 日期目錄被同名檔案擋住時，不應破壞來源或既有檔案。
    MakeFile(root "\20261008", "keep")
    Assert.AssertEquals("", CopyToDateDir(src, root, "20261008"), "無法建立目錄")
    Assert.AssertEquals("keep", FileRead(root "\20261008"), "保留原檔")
    Assert.AssertEquals("v2", FileRead(src), "複製失敗後保留來源")
}
