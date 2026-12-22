# 由 capture_asset.ahk 傳入螢幕矩形與暫存 PNG 路徑。參數和腳本分開，中文路徑無須再次跳脫。
param(
    [Parameter(Mandatory)][int] $X,
    [Parameter(Mandatory)][int] $Y,
    [Parameter(Mandatory)][ValidateRange(1, 500)][int] $Width,
    [Parameter(Mandatory)][ValidateRange(1, 500)][int] $Height,
    [Parameter(Mandatory)][string] $OutputPath
)

[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -Namespace Capture -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
[Capture.Native]::SetProcessDPIAware() | Out-Null
$bitmap = [System.Drawing.Bitmap]::new($Width, $Height)
try {
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.CopyFromScreen($X, $Y, 0, 0, $bitmap.Size)
        $bitmap.Save($OutputPath, [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $graphics.Dispose()
    }
} finally {
    $bitmap.Dispose()
}
