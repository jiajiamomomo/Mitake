#Requires AutoHotkey v2.0
#Include ..\lib\utils.ahk
#Include helpers\assert.ahk
#Include helpers\workspace.ahk

RunUtilsTests() {
    FileAppend("Running Utils Tests...`n", "*")
    Assert.Run(Test_GetCfg, Test_EnsureIniEnc_AtomicConversion, Test_LogMsg
        , Test_WriteRotatingLog, Test_DisplayBounds, Test_IsSupportedRes)
}

Test_GetCfg() {
    ; 特殊值只寫入副本，避免設定遺漏時剛好與程式預設相同而誤判通過。
    IniWrite("中文值", AppPaths.IniFile, "TestOnly", "Name")
    IniWrite("", AppPaths.IniFile, "TestOnly", "Blank")
    Assert.AssertEquals("中文值", GetCfg("TestOnly", "Name"), "讀取中文設定")
    for key in ["Blank", "Missing"]
        Assert.AssertEquals("預設", GetCfg("TestOnly", key, "預設"), key " 應採用預設值")
    Assert.AssertEquals("預設", GetCfg("MissingSection", "Name", "預設"), "不存在的區段")
}

Test_EnsureIniEnc_AtomicConversion() {
    dir := NewTmpDir("ini")
    Assert.AssertTrue(!EnsureIniEnc(dir "\missing.ini"), "找不到 INI 時應回傳失敗")

    ; Windows INI API 需要 FF FE。用 IniRead 驗證轉碼後的實際讀取結果。
    ; 非 UTF-8 的來源以本機 CP0 解碼，只有繁中系統能以 CP950 驗證中文。
    encodings := ["UTF-8-RAW", "UTF-8", "UTF-16"]
    if (DllCall("GetACP") == 950)
        encodings.Push("CP950")
    for enc in encodings {
        path := dir "\" enc ".ini"
        FileAppend("[測試]`n名稱=三竹`n", path, enc)
        Assert.AssertTrue(EnsureIniEnc(path), enc " 應轉換成功")
        raw := FileRead(path, "RAW")
        Assert.AssertTrue(raw.Size >= 2 && NumGet(raw, 0, "UShort") == 0xFEFF, enc " 缺少 UTF-16 LE BOM")
        Assert.AssertEquals("三竹", IniRead(path, "測試", "名稱", ""), enc " 中文內容")
        Assert.AssertTrue(EnsureIniEnc(path), enc " 第二次檢查應成功")
        Assert.AssertEquals(raw.Size, FileGetSize(path), enc " 重複轉碼不應增加 BOM")
    }

    ; 拒絕刪除共享權限，讓 MoveFileExW 失敗。原始檔必須可復原且不留半成品。
    path := dir "\locked.ini"
    FileAppend("保留原始內容", path, "UTF-8-RAW")
    lock := FileOpen(path, "r -d")
    try {
        Assert.AssertTrue(!EnsureIniEnc(path), "無法替換時應回報失敗")
    } finally {
        lock.Close()
    }
    Assert.AssertEquals("保留原始內容", FileRead(path, "UTF-8"), "失敗時應保留原檔")
    Assert.AssertTrue(!FileExist(path ".tmp-*"), "轉換失敗應移除暫存檔")
}

Test_LogMsg() {
    ; 既有 app.log 不能證明本次真的寫入，須核對這筆訊息及等級。
    LogMsg("測試日誌內容", "WARN")
    logFile := AppPaths.LogDir "\app.log"
    Assert.AssertTrue(FileExist(logFile) && InStr(FileRead(logFile, "UTF-8"), "[WARN] 測試日誌內容")
        , "測試日誌應包含本次 WARN 訊息")
}

Test_WriteRotatingLog() {
    dir := NewTmpDir("rotation")
    logFile := dir "\app.log"
    ; 每筆超過上限的一半，故每寫入一次就會輪替，能明確檢查新舊順序。
    Loop 5
        WriteRotatingLog(logFile, "[INFO] 第" A_Index "筆測試訊息，觸發輪替`n", 80, 2)
    for index, path in [logFile, logFile ".1", logFile ".2"] {
        Assert.AssertTrue(FileGetSize(path) <= 80, path " 超過位元組上限")
        Assert.AssertTrue(InStr(FileRead(path, "UTF-8"), "第" (6 - index) "筆"), path " 輪替順序")
    }
    Assert.AssertTrue(!FileExist(logFile ".3"), "備份只保留兩份")

    ; 過長的中文字串須以 UTF-8 位元組計算上限，包含 BOM 與截斷標記。
    longLine := ""
    Loop 200
        longLine .= "中"
    WriteRotatingLog(logFile, longLine "`n", 90, 2)
    Assert.AssertTrue(FileGetSize(logFile) <= 90, "截斷後的檔案不可超出上限")
    Assert.AssertTrue(InStr(FileRead(logFile, "UTF-8"), "已截斷"), "過長訊息須留下截斷標記")

    for count in [0, 1] {
        old := dir "\old-" count ".log"
        FileAppend(longLine, old, "UTF-8")
        WriteRotatingLog(old, "new entry`n", 90, count)
        Assert.AssertEquals("new entry", Trim(FileRead(old, "UTF-8"), "`r`n"), "應先輪替已超過上限的舊檔")
        Assert.AssertEquals(count, !!FileExist(old ".1"), "保留 " count " 份備份")
    }
    for invalid in [[63, 1], [90, -1]] {
        rejected := false
        try WriteRotatingLog(logFile, "invalid", invalid*)
        catch ValueError
            rejected := true
        Assert.AssertTrue(rejected, "應拒絕無效上限或負數備份數 " invalid[1] "/" invalid[2])
    }
}

Test_DisplayBounds() {
    ; 副螢幕可能位於負座標，且主螢幕不一定是第 1 台。
    displays := GetAllRes()
    Assert.AssertEquals(MonitorGetCount(), displays.Length, "螢幕數量")
    for index, d in displays {
        Assert.AssertTrue(d.width > 0 && d.height > 0, "螢幕 #" index " 尺寸應為正數")
        Assert.AssertEquals(d.right - d.left, d.width, "螢幕 #" index " 寬")
        Assert.AssertEquals(d.bottom - d.top, d.height, "螢幕 #" index " 高")
        Assert.AssertEquals(d.width "x" d.height, d.str, "螢幕 #" index " 解析度格式")
        Assert.AssertEquals(index == MonitorGetPrimary(), d.isPrimary, "螢幕 #" index " 主螢幕標記")
    }
    primary := GetRes()
    Assert.AssertTrue(primary.isPrimary, "無參數時應取得主螢幕")
    Assert.AssertEquals(displays[MonitorGetPrimary()].str, primary.str, "主螢幕解析度")
    Assert.AssertEquals(IsSupportedRes(primary.str), ValidatePriRes(false), "不支援時回傳 false 且不彈窗")
}

Test_IsSupportedRes() {
    for res, expected in Map("1920x1080", true, "2560x1440", true, "1366x768", false, "3840x2160", false)
        Assert.AssertEquals(expected, IsSupportedRes(res), "支援解析度 " res)
    Assert.AssertTrue(IsSupportedRes("800x600", ["800x600"]), "接受自訂清單")
    Assert.AssertTrue(!IsSupportedRes("1920x1080", []), "空清單不可退回預設值")
}
