$ErrorActionPreference = 'Stop'
$game = 'D:/SteamLibrary/steamapps/common/PBZ/platform/steam'
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw '请先正常退出影之刃零。' }
$proxy = Join-Path $game 'dxgi.dll'
$disabled = Join-Path $game 'dxgi.dll.dlss5-disabled'
if (Test-Path -LiteralPath $disabled) { throw '停用文件已存在，请先检查。' }
if (Test-Path -LiteralPath $proxy) {
    if ((Get-FileHash -LiteralPath $proxy).Hash -ne '0CEE63F9C9F13F3AC909C5B4903F4DBB4B719A7AB3B4F13B0DEAF83C814B94F7') { throw 'dxgi.dll 已变更，停止自动停用。' }
    Rename-Item -LiteralPath $proxy -NewName 'dxgi.dll.dlss5-disabled'
}
Write-Output 'DLSS 5 已停用，UE4SS 保持原样。'
