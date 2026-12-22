#Requires AutoHotkey v2.0
#Include ..\..\lib\utils.ahk

; 每個測試函式是一個案例。摘要統計斷言次數，例外也算一次失敗。
class Assert {
    static passedCount := 0
    static errors := []
    static current := ""

    ; 記錄案例名稱，某一項拋錯時仍繼續其餘案例，方便一次排查多個問題。
    static Run(cases*) {
        for test in cases {
            this.current := test.Name
            try test.Call()
            catch as err
                this.FailError(err)
            finally
                this.current := ""
        }
    }

    static FailError(err) {
        this.Fail(Format("{1} ({2} 第 {3} 行)", err.Message, err.File, err.Line))
    }

    static Fail(message) {
        line := "[FAIL] " this.current " " message "`n"
        this.errors.Push(line)
        FileAppend(line, "*", "UTF-8")
    }

    static AssertTrue(condition, message := "預期條件成立") {
        if condition
            this.passedCount++
        else
            this.Fail(message)
    }

    static AssertEquals(expected, actual, message := "") {
        if (expected == actual)
            this.passedCount++
        else
            this.Fail(Format("{1}　預期「{2}」，實際「{3}」", message, expected, actual))
    }

    ; CI 依退出碼判斷結果。報告保留失敗細節，避免只有總數而無法重現。
    static Summary() {
        failed := this.errors.Length
        summary := Format("`nTest Summary: {1} Total, {2} Passed, {3} Failed.`n"
            , this.passedCount + failed, this.passedCount, failed)
        FileAppend(summary, "*", "UTF-8")
        try {
            logDir := GetRootDir() "\logs"
            DirCreate(logDir)
            report := FileOpen(logDir "\test_result.log", "w", "UTF-8")
            for line in this.errors
                report.Write(line)
            report.Write(summary)
            report.Close()
        } catch as err {
            FileAppend("[WARN] 無法寫入測試報告 " err.Message "`n", "*", "UTF-8")
        }
        return failed == 0 && this.passedCount > 0
    }
}
