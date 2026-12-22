# 在獨立程序內載入每個入口與測試輔助檔，避免其他案例的 #Include 掩蓋相依性缺漏。
# /Validate 不執行頂層指令、熱鍵或 GUI。AHK 發出警告仍可能退出 0，故須一併檢查輸出。
$ErrorActionPreference = 'Stop'
$OutputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$ahk = 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe'
$entries = @(Get-Item -LiteralPath (Join-Path $PSScriptRoot '..\Mitake.ahk'))
$entries += Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ahk' -File -Recurse

$failures = 0
foreach ($entry in $entries) {
    # 由標準輸入指定診斷輸出位置，不改動待測腳本，也不需要人工關閉警告視窗。
    $wrapper = @('#Requires AutoHotkey v2.0', '#Warn All, StdOut', "#Include $($entry.FullName)")
    $report = $wrapper | & $ahk '/ErrorStdOut=UTF-8' '/Validate' '*' 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0 -or $report.Trim()) {
        Write-Output "[FAIL] $($entry.Name) (exit $LASTEXITCODE)"
        Write-Output $report
        $failures++
    }
}
Write-Output "Script validation: $($entries.Count) checked, $failures failed."
if ($failures) { exit 1 }
exit 0
