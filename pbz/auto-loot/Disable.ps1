param([string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ')
$ErrorActionPreference = 'Stop'
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw '请先正常退出影之刃零。' }
$enabled = Join-Path $GameDir 'platform\steam\ue4ss\Mods\PBZAutoLoot\enabled.txt'
if (Test-Path -LiteralPath $enabled) { Remove-Item -LiteralPath $enabled }
Write-Output '自动拾取已停用。已拾取的物品保持原样。'
