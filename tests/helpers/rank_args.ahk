#Requires AutoHotkey v2.0
#Include ..\..\lib\utils.ahk
#Include ..\..\lib\window_control.ahk
#Include ..\..\lib\export.ahk

; 只解析參數，不綁熱鍵、不操作視窗。失敗回傳 false，呼叫端不得猜測匯出範圍。
; 成功時 mode 為 all、category（僅盤後）、single。left 是分類，item 是項目序號。
ParseRankRequest(args, after := false) {
    if (args.Length < 1 || args.Length > (after ? 2 : 1))
        return false
    first := Trim(args[1])
    if (args.Length == 1 && (first = "all" || first == "0"))
        return {mode: "all"}

    ; L,R、L-R 和兩個參數 L R 一律走相同的範圍檢查。
    if (args.Length == 2) {
        second := Trim(args[2])
    } else if after && RegExMatch(first, "^([0-9]+)\s*[,-]\s*([0-9]+)$", &pair) {
        first := pair[1]
        second := pair[2]
    }
    if !ValidIndex(first, after ? GetAfterRankTotalItemsL() : GetPopRankTotalItems())
        return false
    if !after
        return {mode: "single", item: Integer(first)}

    left := Integer(first)
    ; 只有完全省略 R 才代表整類。明傳 0、負數或空字串都屬錯誤。
    if !IsSet(second)
        return {mode: "category", left: left}
    if !ValidIndex(second, GetAfterRankTotalItemsR(left))
        return false
    return {mode: "single", left: left, item: Integer(second)}

    ValidIndex(value, limit) => RegExMatch(value, "^[0-9]+$") && IsInteger(value) && value >= 1 && value <= limit
}
