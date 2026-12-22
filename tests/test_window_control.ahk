#Requires AutoHotkey v2.0
#Include ..\lib\utils.ahk
#Include ..\lib\window_control.ahk
#Include helpers\assert.ahk
#Include helpers\workspace.ahk

; 測試只檢查判定、圖資和拒絕路徑。真實滑鼠落點由 test_coords_click.ahk 驗證。
RunWindowControlTests() {
    FileAppend("Running Window Control Tests...`n", "*")
    Assert.Run(Test_MissingTarget, Test_AssetImages, Test_MissingImage, Test_GetWindowTitles
        , Test_ShouldMaximizeMitakeWin, Test_GetResCoords_DualResolutions
        , Test_GetResCoords_Fallback, Test_TrustedForegroundMeta)
}

Test_MissingTarget() {
    ; 執行器已把副本中的程序名換成不存在的測試名稱。
    Assert.AssertEquals(false, IsMitakeRunning(), "查無三竹程序時應回傳布林 false")
    Assert.AssertEquals(0, FindMitakeWin(), "預設主視窗不存在")
    Assert.AssertEquals(0, WaitMitakeWin("不存在的視窗", 0), "逾時不得傳回其他視窗")
    Assert.AssertTrue(!ClickPoint(10, 10, "不存在的視窗", false), "目標不存在時不得點擊前景視窗")
    context := 123
    Assert.AssertTrue(!GetSafeForegroundContext(0, &context), "無效 HWND 應拒絕操作")
    Assert.AssertEquals(0, context, "拒絕後必須清掉前次前景 HWND")
}

Test_AssetImages() {
    ; 每種解析度使用相同清單。只檢查正數會把 GetImgSize 的 20x20 備援誤當成功。
    ; 讀 PNG 的 IHDR 原始尺寸，重新裁圖時不需同步修改一份尺寸表。
    names := ["menu_證券行情", "熱門排行", "盤後排行", "熱門下拉", "盤後下拉L", "盤後下拉R", "資料匯出"]
    for res in ["1920x1080", "2560x1440"] {
        for name in names {
            path := GetAssetImgPath(name, res)
            label := res " " name
            Assert.AssertEquals(GetRootDir() "\assets\" res "\" name ".png", path, label " 路徑與副檔名")
            Assert.AssertTrue(FileExist(path), label " 缺少圖檔")
            if !FileExist(path)
                continue
            header := FileRead(path, "RAW m24")
            if (header.Size < 24 || NumGet(header, 0, "UInt") != 0x474E5089) {
                Assert.Fail(label " PNG 標頭無效")
                continue
            }
            GetImgSize(path, &w, &h)
            Assert.AssertEquals(PngUInt(header, 16), w, label " 寬度")
            Assert.AssertEquals(PngUInt(header, 20), h, label " 高度")
        }
    }
    ; PNG 以 big-endian 存放四位元組的寬、高。
    PngUInt(buf, offset) {
        value := 0
        Loop 4
            value := value * 256 + NumGet(buf, offset + A_Index - 1, "UChar")
        return value
    }
}

Test_MissingImage() {
    path := GetAssetImgPath("熱門排行.png", "3840x2160")
    Assert.AssertEquals(GetRootDir() "\assets\3840x2160\熱門排行.png", path, "缺圖不可借用其他解析度")
    Assert.AssertTrue(!FileExist(path), "不支援的解析度應缺圖")
    missing := NewTmpDir("missing") "\missing.png"
    GetImgSize(missing, &w, &h)
    Assert.AssertEquals(20, w, "缺圖備援寬度")
    Assert.AssertEquals(20, h, "缺圖備援高度")
    result := FindClickImg(missing)
    Assert.AssertTrue(!result.found && result.x == 0 && result.y == 0, "缺圖時不得提供點擊座標")
}

Test_GetWindowTitles() {
    Assert.AssertEquals("三竹股市", GetMainWinTitle(), "主視窗標題")
    Assert.AssertEquals("熱門排行", GetPopRankWinTitle(), "熱門排行標題")
    Assert.AssertEquals("盤後排行", GetAfterRankWinTitle(), "盤後排行標題")
}

Test_ShouldMaximizeMitakeWin() {
    for title in ["三竹股市", "熱門排行", "盤後排行", "綜合報價"]
        Assert.AssertTrue(ShouldMaximizeMitakeWin("三竹股市.exe", title, "三竹股市.exe"), "可最大化 " title)
    for title in ["", "   `t", "三竹股市 - 提示", "熱門排行說明"]
        Assert.AssertTrue(!ShouldMaximizeMitakeWin("三竹股市.exe", title, "三竹股市.exe"), "拒絕非精確標題 [" title "]")
    Assert.AssertTrue(!ShouldMaximizeMitakeWin("notepad.exe", "三竹股市", "三竹股市.exe"), "拒絕其他程序的同名視窗")
    Assert.AssertTrue(ShouldMaximizeMitakeWin("custom.exe", "盤後排行", "custom.exe"), "接受設定的程序名稱")
}

Test_GetResCoords_DualResolutions() {
    ; 這是隨專案出貨的校正值。2560x1440 尚未校正資料匯出，缺圖時必須停止。
    cases := [
        ["SecuritiesQuote", 337, 15, 337, 14],
        ["PopularRanking", 77, 80, 78, 80],
        ["AfterMarketRanking", 78, 110, 78, 110],
        ["MenuBar", 35, 45, 35, 45],
        ["ExportButton", 1777, 50, 0, 0]
    ]
    for row in cases {
        for index, res in ["1920x1080", "2560x1440"] {
            coords := GetResCoords(row[1], 0, 0, res)
            Assert.AssertEquals(row[2 * index], coords.x, row[1] " " res " X")
            Assert.AssertEquals(row[2 * index + 1], coords.y, row[1] " " res " Y")
        }
    }

    ; 無頭主機可能是其他解析度，預期值應與明確指定該解析度一致。
    auto := GetResCoords("SecuritiesQuote")
    explicit := GetResCoords("SecuritiesQuote", 0, 0, GetRes().str)
    Assert.AssertEquals(explicit.x, auto.x, "自動偵測主螢幕 X")
    Assert.AssertEquals(explicit.y, auto.y, "自動偵測主螢幕 Y")
}

Test_GetResCoords_Fallback() {
    ; 使用獨立區段驗證舊鍵名、優先順序、單軸缺值及格式錯誤，不改動校正資料。
    section := "TestCoords"
    for key, value in Map("1920x1080_ClickX", "11", "1920x1080_ClickY", "22"
        , "ClickX_1920x1080", "33", "ClickX_2560x1440", "12.5", "ClickY_2560x1440", "abc")
        IniWrite(value, AppPaths.IniFile, section, key)
    coords := GetResCoords(section, 0, 0, "1920x1080")
    Assert.AssertEquals(33, coords.x, "優先讀取 ClickX_解析度")
    Assert.AssertEquals(22, coords.y, "缺少新鍵時支援 解析度_ClickY")
    invalid := GetResCoords(section, 0, 0, "2560x1440")
    Assert.AssertTrue(invalid.x == 0 && invalid.y == 0, "小數和非數字不得轉成點擊座標")
    fallback := GetResCoords("NonExistentSection", 99, 199, "1920x1080")
    Assert.AssertTrue(fallback.x == 99 && fallback.y == 199, "缺少區段時沿用呼叫端備援值")
    unsupported := GetResCoords("MenuBar", 0, 0, "3840x2160")
    Assert.AssertTrue(unsupported.x == 0 && unsupported.y == 0, "不支援時不可跨解析度備援")
}

Test_TrustedForegroundMeta() {
    ; 同 RootOwner 及同程序無標題是兩個獨立條件，必須分開驗證。
    Assert.AssertTrue(IsTrustedForegroundMeta(100, 100, 10, 10, "功能選單"), "同根視窗的具名浮層")
    Assert.AssertTrue(IsTrustedForegroundMeta(100, 100, 10, 20, ""), "同程序無標題選單")
    Assert.AssertTrue(IsTrustedForegroundMeta(100, 100, 10, 20, "  `t"), "空白標題選單")
    Assert.AssertTrue(!IsTrustedForegroundMeta(100, 200, 10, 10, ""), "不同程序即使同根也要拒絕")
    Assert.AssertTrue(!IsTrustedForegroundMeta(100, 100, 10, 20, "盤後排行"), "同程序其他具名視窗")
    Assert.AssertTrue(!IsTrustedForegroundMeta(0, 0, 10, 10, ""), "未知 PID 不可信")
    Assert.AssertTrue(!IsTrustedForegroundMeta(100, 100, 0, 0, "其他"), "未知根視窗不得視為同根")
}
