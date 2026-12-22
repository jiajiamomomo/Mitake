#Requires AutoHotkey v2.0
#Include ..\..\lib\utils.ahk
#Include ..\..\lib\window_control.ahk
#Include ..\..\lib\export.ahk
#Include rank_args.ahk

; 僅供兩支實機匯出入口共用。全批會暫存 OUT 並清理 Excel，執行中勿另外開啟 Excel。
; 單項或整類直接呼叫單項函式，沒有批次暫存，請先確認 OUT 不含同名檔。
SetTitleMatchMode(2)
DetectHiddenWindows(false)
manualCancelled := false

; $ 避免三竹重設下拉選單所送的 Esc 自行觸發。批次須讓 finally 先還原 OUT。
$Esc:: {
    global manualCancelled
    if IsExportRunActive() {
        manualCancelled := true
        RequestExportCancel()
    } else {
        ExitApp(2)
    }
}

RunManualRank(after := false) {
    title := after ? "盤後排行匯出驗證" : "熱門排行匯出驗證"
    args := A_Args
    if !args.Length {
        prompt := after
            ? Format("輸入分類 1~{1} 匯出整類，或輸入 L,R 匯出單項（例 1,3）。", GetAfterRankTotalItemsL())
            : Format("輸入熱門排行項目序號 1~{1}。", GetPopRankTotalItems())
        ib := InputBox(prompt "`n輸入 0 或 all 匯出全部。", title, "w400 h150", after ? "1,1" : "1")
        if (ib.Result != "OK")
            return 2
        args := [ib.Value]
    }

    request := ParseRankRequest(args, after)
    if !request {
        MsgBox("參數格式或序號範圍無效，未執行匯出。請不帶參數啟動以查看用法。", title, "Icon!")
        return 1
    }
    if (request.mode == "all") {
        result := after ? ExportAfterRankAll(true) : ExportPopRankAll(true)
        return manualCancelled ? 2 : (result.failed.Length || result.aborted ? 1 : 0)
    }

    if !ValidatePriRes()
        return 1
    if after && !ExportAfterRankItemL(request.left) {
        MsgBox("盤後排行分類 #" request.left " 選取失敗，詳見 logs\app.log。", title, "Icon!")
        return 1
    }
    if (request.mode == "category") {
        dateStr := FormatTime(A_Now, "yyyyMMdd")
        total := GetAfterRankTotalItemsR(request.left)
        count := 0
        Loop total {
            if ExportAfterRankItemR(A_Index, request.left, dateStr)
                count++
        }
        msg := Format("分類 L{1} 成功 {2} / {3} 項", request.left, count, total)
        ok := count == total
    } else {
        ok := after ? ExportAfterRankItemR(request.item, request.left) : ExportPopRankItem(request.item)
        label := after ? Format("L{1}-R{2}", request.left, request.item) : "#" request.item
        msg := label " 匯出" (ok ? "成功" : "失敗")
    }
    MsgBox(msg "。`n詳見 logs\app.log。", title, ok ? "Iconi" : "Icon!")
    return ok ? 0 : 1
}
