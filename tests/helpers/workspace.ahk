#Requires AutoHotkey v2.0
#Include ..\..\lib\utils.ahk

; 每次執行只擁有一個新建的根目錄。若同名目錄已存在，絕不清空或接管。
class TestWorkspace {
    static root := ""

    static Start() {
        dir := A_Temp "\MitakeTests-" DllCall("GetCurrentProcessId") "-" A_TickCount
        if FileExist(dir)
            throw Error("測試目錄已存在 " dir)
        DirCreate(dir)
        this.root := dir

        ; GetCfg 會自動轉碼，LogMsg 會輪替日誌。兩者都只可寫入暫存區。
        AppPaths.IniFile := dir "\settings.ini"
        AppPaths.LogDir := dir "\logs"
        FileCopy(GetRootDir() "\config\settings.ini", AppPaths.IniFile)
        if !EnsureIniEnc(AppPaths.IniFile)
            throw Error("無法讀取設定檔副本")
        ; 即使日後序號檢查退化，也找不到使用者的三竹視窗。
        IniWrite("MitakeTest-" DllCall("GetCurrentProcessId") ".exe", AppPaths.IniFile, "App", "ProcessName")
    }

    static Clean() {
        if (this.root != "") {
            DirDelete(this.root, true)
            this.root := ""
        }
    }
}

; 案例只需申請子目錄，無論斷言或 I/O 是否失敗，都由 runner 的 finally 清理。
NewTmpDir(name) {
    static index := 0
    if !TestWorkspace.root
        throw Error("請透過 tests\run_tests.ahk 執行")
    dir := TestWorkspace.root "\" (++index) "-" name
    DirCreate(dir)
    return dir
}
