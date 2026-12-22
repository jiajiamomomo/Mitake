#Requires AutoHotkey v2.0
#Include ..\lib\utils.ahk
#Include ..\lib\window_control.ahk

; 實機校正只驗證 settings.ini 的 Client 座標，不走圖像備援。
; 先關閉待測排行視窗，避免把已開啟的舊視窗當成點擊成功。
TestCoordinateClick(targetSection, targetName, showDialog := true) {
    title := targetSection == "PopularRanking" ? GetPopRankWinTitle() : GetAfterRankWinTitle()
    res := GetRes()
    menuPoint := GetResCoords("SecuritiesQuote", 0, 0, res.str)
    rank := GetResCoords(targetSection, 0, 0, res.str)
    oldMouse := CoordMode("Mouse", "Client")
    oldTip := CoordMode("ToolTip", "Client")
    try {
        if !ValidatePriRes(false)
            throw Error("不支援目前主螢幕解析度 " res.str)
        if (menuPoint.x <= 0 || menuPoint.y <= 0 || rank.x <= 0 || rank.y <= 0)
            throw Error("設定檔缺少有效的選單座標。")
        if FindMitakeWin(title)
            throw Error("請先關閉已開啟的「" title "」視窗再測試。")
        if !LaunchMitake()
            throw Error("無法啟動或切換至三竹股市。")
        main := FindMitakeWin()
        if !main || !WinActive(main)
            throw Error("三竹主視窗不在前景。")
        Sleep(500)

        TipAndClick("1/2", "證券行情", menuPoint)
        Sleep(400) ; 自繪下拉需要展開時間，第二次點擊前不可重新啟用主視窗。
        TipAndClick("2/2", targetName, rank)
        hwnd := WaitMitakeWin(title, 5)
        if !hwnd || !ActivateMitake(hwnd)
            throw Error("未能開啟並啟用指定的排行視窗。")
        msg := Format("已開啟「{1}」。證券行情 ({2}, {3})，排行 ({4}, {5})。"
            , targetName, menuPoint.x, menuPoint.y, rank.x, rank.y)
        ok := true
    } catch as err {
        msg := targetName " 校正失敗，" err.Message
        ok := false
    } finally {
        ToolTip()
        CoordMode("Mouse", oldMouse)
        CoordMode("ToolTip", oldTip)
    }
    LogMsg(msg, ok ? "INFO" : "WARN")
    if showDialog
        MsgBox(msg, "相對座標點擊測試", ok ? "Iconi" : "Icon!")
    return ok

    TipAndClick(step, label, point) {
        if !GetSafeForegroundContext(main, &context)
            throw Error("前景視窗已變更，停止點擊。")
        WinGetClientPos(, , &w, &h, context)
        if (point.x >= w || point.y >= h)
            throw Error(label " 座標超出視窗。")
        ToolTip(Format("【{1}】{2}`n{3} ({4}, {5})", step, label, res.str, point.x, point.y), point.x, point.y + 25)
        MouseMove(point.x, point.y, 10)
        Sleep(800)
        ToolTip()
        ; 提示期間焦點可能被搶走，點擊前再次核對原本的 Client 座標系。
        if !GetSafeForegroundContext(main, &current) || current != context || !ClickPoint(point.x, point.y, main, false)
            throw Error(label " 點擊已取消。")
    }
}

; CLI 與 GUI 使用同一條測試路徑，單項失敗也必須傳回非零退出碼。
RunCoordCheck(action) {
    switch StrLower(action) {
        case "pop", "popular", "熱門排行":
            return TestCoordinateClick("PopularRanking", "熱門排行")
        case "after", "aftermarket", "盤後排行":
            return TestCoordinateClick("AfterMarketRanking", "盤後排行")
        case "all", "全部":
            popOk := TestCoordinateClick("PopularRanking", "熱門排行", false)
            Sleep(1000)
            afterOk := TestCoordinateClick("AfterMarketRanking", "盤後排行", false)
            MsgBox(Format("熱門排行：{1}`n盤後排行：{2}`n詳見 logs\app.log。"
                , popOk ? "成功" : "失敗", afterOk ? "成功" : "失敗")
                , "測試完成", popOk && afterOk ? "Iconi" : "Icon!")
            return popOk && afterOk
        default:
            MsgBox("未知動作：" action, "座標點擊測試", "Icon!")
            return false
    }
}

if A_Args.Length
    ExitApp(RunCoordCheck(A_Args[1]) ? 0 : 1)

testGui := Gui("+AlwaysOnTop", "三竹股市 - 相對座標點擊測試工具")
testGui.SetFont("s10", "Microsoft JhengHei")
testGui.Add("Text", "w320", "主螢幕 " GetRes().str "。請先關閉待測排行視窗。")
for actionName in ["熱門排行", "盤後排行", "全部"] {
    button := testGui.Add("Button", "w320 h35 y+8", "測試 " actionName)
    button.OnEvent("Click", RunPanelCheck.Bind(actionName))
}
testGui.Add("Button", "w320 h30 y+15", "關閉測試工具").OnEvent("Click", (*) => ExitApp())
testGui.OnEvent("Close", (*) => ExitApp())
testGui.Show("w360")

RunPanelCheck(action, *) {
    testGui.Hide()
    try RunCoordCheck(action)
    finally testGui.Show()
}
