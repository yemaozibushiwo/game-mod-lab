param([string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ')
$ErrorActionPreference = 'Stop'
$binDir = Join-Path $GameDir 'platform\steam'
if (!(Test-Path -LiteralPath (Join-Path $binDir 'ue4ss\UE4SS.dll'))) {
    throw 'Install the PBZ-specific UE4SS package in platform\steam first. See README.md.'
}
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw 'Close PBZ before installing.' }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupDir = Join-Path $PSScriptRoot "..\..\backups\PBZ-health-pool-$stamp"
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $GameDir 'ProjectPBZ\Saved\SaveGames') -Destination $backupDir -Recurse
$destination = Join-Path $binDir 'ue4ss\Mods\PBZHealthPool'
if (Test-Path -LiteralPath $destination) { Copy-Item -LiteralPath $destination -Destination $backupDir -Recurse }
New-Item -ItemType Directory -Path $destination -Force | Out-Null
Copy-Item -Path (Join-Path $PSScriptRoot 'PBZHealthPool\*') -Destination $destination -Recurse -Force
Write-Output "Installed: $destination"
Write-Output "Backup: $backupDir"
