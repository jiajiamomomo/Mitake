#Requires AutoHotkey v2.0
#Include ..\lib\utils.ahk
#Include ..\lib\window_control.ahk
#Include ..\lib\export.ahk
#Include helpers\assert.ahk
#Include helpers\workspace.ahk

; 只驗證設定、導航計畫、批次統計和中止行為。CSV 及 Excel 另有獨立測試集。
RunExportTests() {
    FileAppend("Running Export Tests...`n", "*")
    Assert.Run(Test_RankSettings, Test_RankSettingsFallback, Test_ExportAssets
        , Test_DropdownNavigationPlan, Test_ExportItemBounds, Test_ExportRunState
        , Test_PopRankBatch, Test_AfterRankBatch, Test_AfterRankCancel)
}

Test_RankSettings() {
    ; 依兩份匯出規格核對隨專案提供的設定，避免直接以待測函式計算期望值。
    Assert.AssertEquals(44, GetPopRankTotalItems(), "熱門排行總數")
    expected := [10, 10, 4, 8, 4]
    Assert.AssertEquals(expected.Length, GetAfterRankTotalItemsL(), "左側分類數")
    for left, total in expected
        Assert.AssertEquals(total, GetAfterRankTotalItemsR(left), "盤後分類 " left " 子項目數")
    Assert.AssertEquals(GetRootDir() "\熱門排行", GetPopRankDstRoot(), "熱門排行目的地")
    Assert.AssertEquals(GetRootDir() "\盤後排行", GetAfterRankDstRoot(), "盤後排行目的地")
    for section in ["PopularRanking", "AfterMarketRanking"] {
        expectedDir := IniRead(AppPaths.IniFile, section, "OutDir")
        Assert.AssertEquals(RTrim(expectedDir, "\"), GetExportOutDir(section), section " 匯出目錄")
    }
}

Test_RankSettingsFallback() {
    ; 人工設定與出廠值刻意不同，避免讀錯區段或直接回傳預設值也通過。
    ; 暫時切換檔案，勿讓異常設定影響其餘案例。
    original := AppPaths.IniFile
    try {
        AppPaths.IniFile := NewTmpDir("counts") "\custom.ini"
        FileAppend("[PopularRanking]`nTotalItems=7`nOutDir=C:\熱門\`n"
            . "[AfterMarketRanking]`nTotalItemsL=2`nTotalItemsR1=6`nTotalItemsR2=0`n"
            . "TotalItemsR3=bad`nOutDir=C:\盤後\`n", AppPaths.IniFile, "UTF-16")
        Assert.AssertEquals(7, GetPopRankTotalItems(), "自訂熱門總數")
        Assert.AssertEquals(2, GetAfterRankTotalItemsL(), "自訂盤後分類數")
        Assert.AssertEquals(6, GetAfterRankTotalItemsR(1), "自訂右側項目數")
        Assert.AssertEquals(10, GetAfterRankTotalItemsR(2), "項目數為零時採分類預設")
        Assert.AssertEquals(4, GetAfterRankTotalItemsR(3), "非數字時採分類預設")
        Assert.AssertEquals("C:\熱門", GetExportOutDir("PopularRanking"), "熱門 OUT 移除尾端斜線")
        Assert.AssertEquals("C:\盤後", GetExportOutDir("AfterMarketRanking"), "盤後 OUT 移除尾端斜線")
        Assert.AssertEquals("D:\Program Files\MitakeGU\USER\OUT", GetExportOutDir("missing"), "預設 OUT")
        IniWrite("-1", AppPaths.IniFile, "PopularRanking", "TotalItems")
        IniWrite("2.5", AppPaths.IniFile, "AfterMarketRanking", "TotalItemsL")
        Assert.AssertEquals(44, GetPopRankTotalItems(), "熱門總數為負")
        Assert.AssertEquals(5, GetAfterRankTotalItemsL(), "分類數為小數")
    } finally {
        AppPaths.IniFile := original
    }
}

Test_ExportAssets() {
    for row in [[PopRankAssets(), ["熱門下拉.png", "資料匯出.png"]]
        , [AfterRankAssets(), ["盤後下拉L.png", "盤後下拉R.png", "資料匯出.png"]]] {
        actual := row[1], expected := row[2]
        Assert.AssertEquals(expected.Length, actual.Length, expected[1] " 必要圖檔數")
        for index, name in expected
            Assert.AssertEquals(name, actual[index], "必要圖檔 " name)
        for res in ["1920x1080", "2560x1440"]
            Assert.AssertTrue(HasResAssets(actual, res), res " " expected[1] " 圖檔必須齊全")
        Assert.AssertTrue(!HasResAssets(actual, "3840x2160"), expected[1] " 不跨解析度取圖")
    }
    Assert.AssertTrue(!HasResAssets(["熱門下拉.png", "不存在.png"], "1920x1080"), "任一圖檔缺失均須中止")
}

Test_DropdownNavigationPlan() {
    ; 曾出現第 3 項起停在第 2 項。核對完整順序，不能只數 Down 或檢查頭尾。
    for row in [[1, false], [3, false], [44, false], [1, true], [10, true]] {
        n := row[1], after := row[2]
        expected := (after ? "Home " : "") "PgUp PgUp PgUp PgUp PgUp "
        Loop n - 1
            expected .= "Down "
        actual := ""
        for key in BuildDropdownNavPlan(n, after)
            actual .= key " "
        Assert.AssertEquals(expected "Enter", RTrim(actual), (after ? "盤後" : "熱門") " #" n)
    }
}

Test_ExportItemBounds() {
    ; 只送無效序號，合法序號會操作真實桌面。上界應跟著各分類設定變動。
    for n in [0, -1, 1.5, "abc", GetPopRankTotalItems() + 1]
        Assert.AssertTrue(!ExportPopRankItem(n), "拒絕熱門序號 " n)
    for n in [0, -1, 1.5, "abc", GetAfterRankTotalItemsL() + 1]
        Assert.AssertTrue(!ExportAfterRankItemL(n), "拒絕盤後分類 " n)
    for n in [-1, 1.5, "abc", GetAfterRankTotalItemsL() + 1]
        Assert.AssertTrue(!ExportAfterRankItemR(1, n), "右側匯出拒絕分類 " n)
    for n in [0, -1, 1.5, "abc", 11]
        Assert.AssertTrue(!ExportAfterRankItemR(n), "未指定分類時拒絕右側項目 " n)
    Loop GetAfterRankTotalItemsL() {
        left := A_Index
        Assert.AssertTrue(!ExportAfterRankItemR(GetAfterRankTotalItemsR(left) + 1, left), "超出 L" left " 上限")
    }
}

Test_ExportRunState() {
    ; BeginExportRun 會啟動可操作 Excel 的計時器。直到 EndExportRun 停掉它前，
    ; 用 Critical 禁止計時器插入，測試中只讀取基準，絕不關閉真實視窗。
    previous := Critical()
    try {
        Assert.AssertTrue(!RequestExportCancel(), "閒置時拒絕取消")
        Assert.AssertTrue(BeginExportRun("測試匯出", false), "第一個批次應取得鎖")
        Assert.AssertTrue(IsExportRunActive(), "批次執行中")
        base := ExportRunState.ExcelBaseline
        Assert.AssertTrue(Type(base.pids) == "Map" && Type(base.hwnds) == "Map", "啟動時擷取 Excel 基準")
        Assert.AssertTrue(RequestExportCancel() && IsExportCancelled(), "接受取消請求")
        Assert.AssertTrue(!BeginExportRun("重疊匯出", false), "拒絕重入")
        Assert.AssertEquals("測試匯出", ExportRunState.Kind, "重入不得改寫批次名稱")
        Assert.AssertTrue(base == ExportRunState.ExcelBaseline && IsExportCancelled(), "重入保留基準與取消請求")
    } finally {
        EndExportRun()
        Critical(previous)
    }
    Assert.AssertTrue(!IsExportRunActive() && !IsExportCancelled(), "結束時釋放鎖並清除取消狀態")
    Assert.AssertEquals("", ExportRunState.Kind, "清除批次名稱")
    Assert.AssertEquals("", ExportRunState.ExcelBaseline, "清除 Excel 基準")
}

; 以替身取代實機點擊，直接驗證正式迴圈的執行順序、共用日期及成功／失敗清單。
Test_PopRankBatch() {
    calls := ""
    ExportItem(n, dateStr) {
        calls .= n "@" dateStr " "
        if (n == 3)
            ExportRunState.CancelRequested := true
        return n != 2
    }
    result := {total: 4, ok: [], failed: [], aborted: false}
    try {
        RunPopRankItems(result, "20261007", ExportItem)
        Assert.AssertEquals("1@20261007 2@20261007 3@20261007 ", calls, "失敗後繼續，中止後不再執行第 4 項")
        Assert.AssertTrue(result.aborted, "執行中取消必須標記中止")
        Assert.AssertTrue(result.ok.Length == 1 && result.ok[1] == 1, "中止中的項目不計成功")
        Assert.AssertTrue(result.failed.Length == 1 && result.failed[1] == 2, "記錄第 2 項失敗")
    } finally {
        ExportRunState.CancelRequested := false
    }
}

Test_AfterRankBatch() {
    ; 第 3 類選取失敗，必須跳過 4 個右側操作，保留全部失敗標籤，再繼續第 4 類。
    leftCalls := "", rightCalls := 0
    SelectLeft(left) {
        leftCalls .= left
        return left != 3
    }
    ExportRight(right, left, dateStr) {
        rightCalls++
        if (left == 3 || dateStr != "20261007")
            throw Error("不應執行的分類或日期 " left "/" dateStr)
        return !(left == 4 && right == 2)
    }
    result := {total: 36, ok: [], failed: [], aborted: false}
    RunAfterRankItems(result, 5, "20261007", SelectLeft, ExportRight)
    Assert.AssertEquals("12345", leftCalls, "走訪全部左側分類")
    Assert.AssertEquals(32, rightCalls, "只處理成功選取的分類")
    Assert.AssertTrue(!result.aborted && result.ok.Length == 31, "單項失敗不應中止批次")
    failures := ""
    for tag in result.failed
        failures .= tag " "
    Assert.AssertEquals("L3-R1 L3-R2 L3-R3 L3-R4 L4-R2 ", failures, "分類與單項失敗標籤")
    Assert.AssertEquals("L5-R4", result.ok[-1], "最後一個分類仍應完成")
}

Test_AfterRankCancel() {
    ; 取消可能發生在左側選取或右側匯出途中，當下項目都不算失敗。
    Cancel(*) {
        ExportRunState.CancelRequested := true
        return false
    }
    Unexpected(*) {
        throw Error("左側取消後不應進入右側")
    }
    for step in ["左", "右"] {
        result := {total: 36, ok: [], failed: [], aborted: false}
        try {
            RunAfterRankItems(result, 5, "20261007", step == "左" ? Cancel : (*) => true
                , step == "右" ? Cancel : Unexpected)
            Assert.AssertTrue(result.aborted, step "側取消應中止")
            Assert.AssertTrue(!result.ok.Length && !result.failed.Length, step "側取消不應列入統計")
        } finally {
            ExportRunState.CancelRequested := false
        }
    }
}
