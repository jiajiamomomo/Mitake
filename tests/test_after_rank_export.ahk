#Requires AutoHotkey v2.0
#SingleInstance Ignore

; 盤後排行實機驗證，會操作滑鼠與鍵盤。執行期間請勿操作桌面或另開 Excel。
; 不帶參數顯示輸入框。1 3、1,3、1-3 均匯出 L1-R3，2 匯出整個分類 2。
; 只有 0 或 all 走完整批次（含 OUT 暫存和 Excel 清理）。Esc 要求中止。
#Include helpers\manual_rank.ahk
ExitApp(RunManualRank(true))
