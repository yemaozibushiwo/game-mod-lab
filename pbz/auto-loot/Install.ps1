param([string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ')
$ErrorActionPreference = 'Stop'
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw '请先正常退出影之刃零。' }
$loader = Join-Path $GameDir 'platform\steam\ue4ss'
if (!(Test-Path -LiteralPath "$loader\UE4SS.dll")) { throw '需要已安装的 PBZ 专用 UE4SS。' }
$backup = Join-Path $PSScriptRoot ('..\..\backups\PBZ-auto-loot-' + (Get-Date -Format yyyyMMdd-HHmmss))
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$save = Join-Path $GameDir 'ProjectPBZ\Saved\SaveGames'
if (Test-Path -LiteralPath $save) { Copy-Item -LiteralPath $save -Destination $backup -Recurse }
$target = Join-Path $loader 'Mods\PBZAutoLoot'
if (Test-Path -LiteralPath $target) { Copy-Item -LiteralPath $target -Destination $backup -Recurse }
New-Item -ItemType Directory -Path $target -Force | Out-Null
Copy-Item -Path "$PSScriptRoot\PBZAutoLoot\*" -Destination $target -Recurse -Force
Write-Output "Installed: $target"
Write-Output "Backup: $backup"
