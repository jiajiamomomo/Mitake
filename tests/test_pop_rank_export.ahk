#Requires AutoHotkey v2.0
#SingleInstance Ignore

; 熱門排行實機驗證，會操作滑鼠與鍵盤。執行期間請勿操作桌面或另開 Excel。
; 不帶參數顯示輸入框，3 匯出第 3 項。
; 只有 0 或 all 走完整批次（含 OUT 暫存和 Excel 清理）。Esc 要求中止。
#Include helpers\manual_rank.ahk
ExitApp(RunManualRank())
