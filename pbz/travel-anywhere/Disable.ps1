param([string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ')
$ErrorActionPreference = 'Stop'
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw 'Close PBZ before disabling Travel Anywhere.' }
$relativePath = 'ProjectPBZ\Content\JavaScript\PBZModsMenu\Mods\PBZTravelAnywhere'
$gameRoot = (Resolve-Path -LiteralPath $GameDir).Path.TrimEnd('\')
$targetPath = Join-Path $gameRoot $relativePath
if (!(Test-Path -LiteralPath $targetPath)) { Write-Output 'Travel Anywhere is already absent.'; return }
$resolvedTarget = (Resolve-Path -LiteralPath $targetPath).Path
if ($resolvedTarget -ne $targetPath -or !( $resolvedTarget.StartsWith($gameRoot + '\', [StringComparison]::OrdinalIgnoreCase))) {
    throw 'Unexpected module path; refusing to move it.'
}
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$backupRoot = Join-Path $repoRoot 'backups'
$backupDir = Join-Path $backupRoot ('PBZ-travel-disabled-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $backupDir | Out-Null
if (!( $backupDir.StartsWith($backupRoot + '\', [StringComparison]::OrdinalIgnoreCase))) { throw 'Unexpected backup path.' }
Move-Item -LiteralPath $resolvedTarget -Destination (Join-Path $backupDir 'PBZTravelAnywhere')
Write-Output "Travel Anywhere disabled. Backup: $backupDir"
