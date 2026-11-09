param([string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ')
$ErrorActionPreference = 'Stop'
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw '请先正常退出影之刃零。' }
$enabled = Join-Path $GameDir 'platform\steam\ue4ss\Mods\PBZWeaponUpgradeTransfer\enabled.txt'
if (Test-Path -LiteralPath $enabled) { Remove-Item -LiteralPath $enabled }
Write-Output '自动转移强化已停用。已保存的武器等级和背包材料保持原样。'
