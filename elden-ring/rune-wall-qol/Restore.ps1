param([Parameter(Mandatory=$true)][string]$Backup)
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue) { throw 'Exit ELDEN RING before restoration.' }
$backupPath=(Resolve-Path -LiteralPath $Backup).Path
$manifest=Get-Content -LiteralPath (Join-Path $backupPath 'install-manifest.json') -Raw | ConvertFrom-Json
$mod=[IO.Path]::GetFullPath((Join-Path $manifest.gameDir 'mod'))
foreach($record in $manifest.files) {
    $target=[IO.Path]::GetFullPath((Join-Path $mod $record.relative))
    if(-not $target.StartsWith($mod+'\',[StringComparison]::OrdinalIgnoreCase)) { throw "Target escapes mod directory: $target" }
    if($record.existed) {
        Copy-Item -LiteralPath (Join-Path $backupPath ('mod\'+$record.relative)) -Destination $target -Force
    } elseif(Test-Path -LiteralPath $target) {
        if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne $record.sha256) { throw "File changed since installation; preserve it and inspect manually: $target" }
        Remove-Item -LiteralPath $target
    }
}
Write-Output 'Restored previous mod files. Save snapshots remain in the backup directory.'
