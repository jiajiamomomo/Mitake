#Requires AutoHotkey v2.0
#SingleInstance Force

#Include ..\lib\utils.ahk

; =============================================================================
; 資產截圖工具：以 1:1 實體像素擷取「非 Hover 狀態」的按鈕圖檔
; 用法：
;   tests\capture_asset.ahk [檔名] [寬] [高]
;   預設：資料匯出.png 24x24
; 操作：將滑鼠指向目標按鈕中心 → 按 F8
;       工具會先把滑鼠移開 (清除 Hover)，等待 400ms 後擷取以原游標為中心的區域，
;       存至 assets\{解析度}\{檔名} (原檔會先備份為 .bak.png)
;   Esc 結束
; =============================================================================

name := A_Args.Length >= 1 ? A_Args[1] : "資料匯出.png"
if (A_Args.Length >= 2 && !IsInteger(A_Args[2])) || (A_Args.Length >= 3 && !IsInteger(A_Args[3])) {
    MsgBox("寬度與高度必須是整數。", "資產截圖", "Icon!")
    ExitApp(1)
}
capW := A_Args.Length >= 2 ? Integer(A_Args[2]) : 24
capH := A_Args.Length >= 3 ? Integer(A_Args[3]) : 24

if !RegExMatch(name, "^[^\\/:*?`"<>|'']+\.png$") {
    MsgBox("檔名必須是單一安全的 PNG 檔名，不可包含路徑或特殊字元。", "資產截圖", "Icon!")
    ExitApp(1)
}
if (capW < 1 || capW > 500 || capH < 1 || capH > 500) {
    MsgBox("截圖尺寸必須介於 1x1 與 500x500。", "資產截圖", "Icon!")
    ExitApp(1)
}

CoordMode("Mouse", "Screen")
CoordMode("ToolTip", "Screen")
SetTimer(ShowTip, 50)

ShowTip() {
    MouseGetPos(&mx, &my)
    ToolTip(Format("擷取 {1} ({2}x{3})`n螢幕座標: {4}, {5}`n[F8] 擷取  [Esc] 結束", name, capW, capH, mx, my), 10, 10)
}

F8:: {
    MouseGetPos(&mx, &my)
    x := mx - capW // 2, y := my - capH // 2
    res := GetRes()
    if !ValidatePriRes() || x < res.left || y < res.top || x + capW > res.right || y + capH > res.bottom {
        LogMsg("擷取區域必須完全位於支援的主顯示器內。", "WARN")
        return
    }

    dir := GetRootDir() "\assets\" res.str
    out := dir "\" name
    tmp := dir "\capture-" DllCall("GetCurrentProcessId") "-" A_TickCount ".tmp"
    SetTimer(ShowTip, 0)
    ToolTip()
    try {
        MouseMove(5, res.height // 2, 0)
        Sleep(400) ; 避免留下 Hover 底色。
        DirCreate(dir)
        ; 先產生新的 PNG。PowerShell 失敗時不應因舊圖仍存在而誤報成功。
        helper := A_ScriptDir "\helpers\capture_asset.ps1"
        cmd := Format('powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{1}" {2} {3} {4} {5} "{6}"'
            , helper, x, y, capW, capH, tmp)
        exitCode := RunWait(cmd, , "Hide")
        if (exitCode != 0 || !FileExist(tmp) || !FileGetSize(tmp))
            throw Error("截圖程序失敗，退出碼 " exitCode)
        if FileExist(out)
            FileCopy(out, RegExReplace(out, "\.png$", ".bak.png"), true)
        FileMove(tmp, out, true)
        msg := Format("已儲存 {1} (螢幕 {2},{3} {4}x{5})", out, x, y, capW, capH)
        ok := true
    } catch as err {
        msg := "截圖失敗，" err.Message
        ok := false
    } finally {
        if FileExist(tmp)
            try FileDelete(tmp)
        MouseMove(mx, my, 0)
        SetTimer(ShowTip, 50)
    }
    LogMsg(msg, ok ? "INFO" : "ERROR")
    MsgBox(msg, "資產截圖", ok ? "Iconi" : "Icon!")
}

Esc:: ExitApp()
