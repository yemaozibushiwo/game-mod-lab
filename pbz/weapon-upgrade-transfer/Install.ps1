param([string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ')
$ErrorActionPreference = 'Stop'
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw '请先正常退出影之刃零。' }
$loader = Join-Path $GameDir 'platform\steam\ue4ss'
if (!(Test-Path -LiteralPath "$loader\UE4SS.dll")) { throw '需要已安装的 PBZ 专用 UE4SS。' }
$exe = Join-Path $GameDir 'platform\steam\PBZ.exe'
if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne '4415933CE33476F14C837ABB61A1B60AF8B78CD81783896501913A7AAC69E423') {
    throw '游戏版本与已验证的 CL-302256_JKS-17280 不一致，未安装。'
}
$backup = Join-Path $PSScriptRoot ('..\..\backups\PBZ-weapon-transfer-install-' + (Get-Date -Format yyyyMMdd-HHmmss))
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$save = Join-Path $GameDir 'ProjectPBZ\Saved\SaveGames'
if (Test-Path -LiteralPath $save) { Copy-Item -LiteralPath $save -Destination $backup -Recurse }
$target = Join-Path $loader 'Mods\PBZWeaponUpgradeTransfer'
if (Test-Path -LiteralPath $target) { Copy-Item -LiteralPath $target -Destination $backup -Recurse }
New-Item -ItemType Directory -Path "$target\Scripts" -Force | Out-Null
foreach ($file in @('main.lua','TransferCore.lua')) {
    Copy-Item -LiteralPath "$PSScriptRoot\PBZWeaponUpgradeTransfer\Scripts\$file" -Destination "$target\Scripts\$file" -Force
    if ((Get-FileHash "$target\Scripts\$file").Hash -ne (Get-FileHash "$PSScriptRoot\PBZWeaponUpgradeTransfer\Scripts\$file").Hash) { throw "安装校验失败：$file" }
}
New-Item -ItemType File -Path "$target\enabled.txt" -Force | Out-Null
Write-Output "Installed: $target"
Write-Output "Backup: $backup"
