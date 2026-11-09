param(
    [string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ',
    [string]$BackupFile = (Join-Path $PSScriptRoot '..\..\backups\PBZ-crash-investigation-20261109-000759\ModsMenu-0.5.1-original.js')
)
$ErrorActionPreference = 'Stop'
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw '请先正常退出影之刃零。' }
$target = Join-Path $GameDir 'ProjectPBZ\Content\JavaScript\PBZModsMenu\Mods\PBZModsMenu\main.js'
if ((Get-FileHash -LiteralPath $BackupFile).Hash -ne '753544CF712F8790D9B9E409380499CCA0FEF5DE6895CEC88276126604605E9A') { throw '备份哈希不符。' }
if ((Get-FileHash -LiteralPath $target).Hash -ne 'B39A2A9E291005EA87D29A60C977DC39212F4BB47920939FDB2A815B7A4CB384') { throw '当前模组已变化；未覆盖。' }
Copy-Item -LiteralPath $BackupFile -Destination $target -Force
Write-Output '已恢复 Mods Menu 0.5.1 原始脚本；存档和其他模组未更改。'
