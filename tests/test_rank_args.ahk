#Requires AutoHotkey v2.0
#Include ..\lib\utils.ahk
#Include ..\lib\window_control.ahk
#Include ..\lib\export.ahk
#Include helpers\assert.ahk
#Include helpers\rank_args.ahk

; 只載入手動工具共用的解析函式。絕不能 #Include 會直接啟動匯出的腳本。
RunRankArgsTests() {
    FileAppend("Running Manual Argument Tests...`n", "*")
    Assert.Run(Test_RankArgs_Valid, Test_RankArgs_RejectInvalid)
}

Test_RankArgs_Valid() {
    for after in [false, true] {
        for arg in ["0", "ALL", " all "] {
            request := ParseRankRequest([arg], after)
            Assert.AssertTrue(request && request.mode == "all", "單一參數 " arg " 可啟動全批")
        }
    }
    pop := ParseRankRequest(["44"])
    Assert.AssertTrue(pop && pop.mode == "single" && pop.item == 44, "熱門末項")
    category := ParseRankRequest(["5"], true)
    Assert.AssertTrue(category && category.mode == "category" && category.left == 5, "盤後只給 L 時匯出整類")
    for args in [["3", "4"], ["3,4"], ["3-4"], [" 3 , 4 "]] {
        item := ParseRankRequest(args, true)
        Assert.AssertTrue(item && item.mode == "single" && item.left == 3 && item.item == 4, "盤後單項 " args[1])
    }
}

Test_RankArgs_RejectInvalid() {
    ; 明確指定無效 R 時，絕不能退回整類。0 或 all 帶有多餘參數也不可啟動全批。
    for args in [[], [""], ["-1"], ["1.5"], ["0", "2"], ["all", "3"], ["1", "2", "3"]] {
        Assert.AssertTrue(!ParseRankRequest(args), "拒絕熱門參數組 #" A_Index)
        Assert.AssertTrue(!ParseRankRequest(args, true), "拒絕盤後參數組 #" A_Index)
    }
    for args in [["45"], ["1,2"], ["1", "2"]]
        Assert.AssertTrue(!ParseRankRequest(args), "熱門不接受 " args[1] " 或多餘參數")
    for args in [["6"], ["3,5"], ["1,0"], ["1", "-1"], ["1", ""], ["1-0"], ["0,1"], ["1,2,3"]]
        Assert.AssertTrue(!ParseRankRequest(args, true), "拒絕盤後無效分類或子項目 #" A_Index)
}
