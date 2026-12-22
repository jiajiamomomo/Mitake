# 測試與維護

在專案根目錄使用 PowerShell。需要 AutoHotkey v2，無頭檢查不需要開啟三竹或 Excel。

```powershell
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
& .\tests\check_scripts.ps1
if ($LASTEXITCODE -ne 0) { throw 'AHK 載入檢查失敗' }

$p = Start-Process -FilePath 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe' `
    -ArgumentList '/ErrorStdOut=UTF-8', 'tests\run_tests.ahk' `
    -NoNewWindow -PassThru -Wait
if ($p.ExitCode -ne 0) { throw "測試失敗，退出碼 $($p.ExitCode)" }
```

1. [check_scripts.ps1](check_scripts.ps1) 逐一載入主程式、測試與輔助檔，以 `/Validate` 檢查語法和相依性，不執行腳本。`#Warn All, StdOut` 將警告送到終端。即使 AHK 回傳 0，有警告也算失敗。
2. [run_tests.ahk](run_tests.ahk) 執行無頭測試。退出碼 0 代表通過，1 代表斷言失敗或執行例外。載入錯誤請先看終端輸出。執行摘要及失敗明細寫入 [logs/test_result.log](../logs/test_result.log)，每次覆寫。總數計算斷言，會隨顯示器數量和系統字碼頁變動。

## 修改程式後該更新哪裡

| 行為 | 案例位置 | 維護重點 |
| --- | --- | --- |
| 設定、日誌、顯示器 | [test_utils.ahk](test_utils.ahk) | 中文 INI 轉碼、替換失敗、輪替位元組上限、主副螢幕邊界。CP950 案例只在系統 ANSI 字碼頁為 950 時執行。 |
| 視窗與圖資 | [test_window_control.ahk](test_window_control.ahk) | 分開測試相同根視窗、無標題浮層及其他程序。增減圖檔要更新圖名清單。變更校正值要同步核對兩種解析度，保留未設定時的保護。 |
| CSV 檔案生命週期 | [test_csv.ahk](test_csv.ahk) | 比對同秒同名等長內容、兩次穩定簽章、共享讀取、暫存失敗復原與同名備份。 |
| 批次匯出 | [test_export.ahk](test_export.ahk) | 項目數、按鍵順序、重入鎖與取消。傳入替代函式執行正式批次迴圈，驗證分類失敗時跳過整類，仍會處理下一類。 |
| Excel 保護 | [test_excel.ahk](test_excel.ahk) | 以假 PID／HWND 測差集，驗證對話框類別、文字及指定 PID 範圍。實機關閉另測。 |
| 手動工具參數 | [test_rank_args.ahk](test_rank_args.ahk) | 更新 [rank_args.ahk](helpers/rank_args.ahk) 時同時測合法值、邊界及多餘參數。`1,0` 必須拒絕，不能匯出整類。 |

## 新增案例與排錯

- 在對應檔案寫一個無參數的 `Test_...()`，把函式名稱加入該檔的 `Assert.Run(...)`。新測試集另須在 `run_tests.ahk` 加入 `#Include` 及 `Run...Tests()`。先確認新案例可偵測預期錯誤，再修改實作。
- 每個檔案直接引用會用到的輔助檔。例如出現 `Specifically: NewTmpDir`，檢查該檔有沒有 `#Include helpers\workspace.ahk`。只跑完整套件可能會因其他檔案先載入而漏掉警告。
- [斷言工具](helpers/assert.ahk) 會記錄失敗函式、期望值和實際值。執行例外另附檔名和行號，其他案例繼續。註解優先寫觸發條件、曾經的錯誤及必須保留的保護行為。
- [測試工作區](helpers/workspace.ahk) 把設定副本和日誌放在當次專用的 `%TEMP%\MitakeTests-...`。用 `NewTmpDir("用途")` 取得子目錄，檔案控制代碼、計時器和全域狀態要在 `finally` 關閉或還原。不要清空固定路徑。`StageExistingCsvs` 需明傳測試備份目錄。
- `showMsgBox := false` 只抑制彈窗。無頭案例不可啟動完整匯出、呼叫有效序號的實機匯出、傳送按鍵或對真實 Excel 差集執行清理。

## 手動實機工具

以下工具請分開執行。需要互動桌面。執行匯出前先確認 OUT 與目的目錄，勿同時操作其他批次或開啟 Excel。用上述 AHK 完整路徑，將 `-ArgumentList` 中的腳本換成下表入口，額外參數各自列為字串。

| 入口 | 操作與成功條件 |
| --- | --- |
| [test_pop_rank_export.ahk](test_pop_rank_export.ahk) | 無參數顯示輸入框。`3` 匯出第 3 項，`0` 或 `all` 匯出全部。核對熱門排行日期目錄、檔名與非空內容。 |
| [test_after_rank_export.ahk](test_after_rank_export.ahk) | `1,3`、`1-3` 或 `1 3` 匯出單項，`2` 匯出整類，`0` 或 `all` 匯出全部。依各分類項目數核對結果。 |
| [test_coords_click.ahk](test_coords_click.ahk) | 先關閉待測排行視窗。`pop`、`after`、`all` 或互動面板。觀察兩個落點，須開啟正確三竹視窗。 |
| [diagnose_export_btn.ahk](diagnose_export_btn.ahk) | 在最大化的熱門排行視窗按 Space 比對，正式容許度為 45。Enter 會實際點擊，須另核對 OUT。Esc 離開。 |
| [test_excel_cleanup.ahk](test_excel_cleanup.ahk) | 會啟動 Excel，僅關閉測試 PID 的新增視窗並驗證原有 PID／HWND。`--headless` 只關閉結果彈窗。逾時保留程序並報失敗，找不到 Excel 回傳 3 表示略過。 |
| [capture_asset.ahk](capture_asset.ahk) | 傳入 PNG 檔名、寬、高。將游標移至主螢幕按鈕中心按 F8，會更新圖資並保留一份 `.bak.png`。檢查裁切及 Hover 顏色，按 Esc 離開。 |

兩個排行工具共用 [manual_rank.ahk](helpers/manual_rank.ahk)。只有全批會暫存 OUT、還原未被取代的 CSV、保留同名舊版及清理新增 Excel。單項或整類沒有這些批次保護。Esc 在全批要求安全中止，等待收尾完成。兩個工具退出碼 0 成功、1 失敗、2 使用者取消。
