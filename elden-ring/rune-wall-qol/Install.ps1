param(
    [Parameter(Mandatory=$true)][string]$BuiltMod,
    [string]$GameDir='D:\SteamLibrary\steamapps\common\ELDEN RING\Game',
    [string]$BackupRoot='D:\EldenRing-Save-Recovery'
)
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue) { throw 'Exit ELDEN RING before installation.' }
$source=(Resolve-Path -LiteralPath $BuiltMod).Path
$game=(Resolve-Path -LiteralPath $GameDir).Path
$report=Get-Content -LiteralPath (Join-Path $source 'verification.json') -Raw | ConvertFrom-Json
if($report.regulationVersion -ne '11711000' -or $report.wallCount -lt 1) { throw 'Missing verified build report.' }
$files=@(Get-ChildItem -LiteralPath $source -Recurse -File | Where-Object {$_.Name -ne 'verification.json'})
$backup=Join-Path ([IO.Path]::GetFullPath($BackupRoot)) ((Get-Date -Format 'yyyy-MM-dd-HHmmss')+'-before-rune-wall-qol')
$mod=Join-Path $game 'mod'
$currentRegulation=Join-Path $mod 'regulation.bin'
if(-not(Test-Path -LiteralPath $currentRegulation)) { $currentRegulation=Join-Path $game 'regulation.bin' }
if((Get-FileHash -LiteralPath $currentRegulation -Algorithm SHA256).Hash -ne $report.sourceRegulationSha256) {
    throw 'The active regulation changed after this build. Rebuild before installing.'
}
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$records=@()
foreach($file in $files) {
    $relative=$file.FullName.Substring($source.Length+1)
    if($relative -ne 'regulation.bin' -and $relative -notmatch '^(event|asset)\\') { throw "Unexpected build file: $relative" }
    $target=Join-Path $mod $relative
    $existed=Test-Path -LiteralPath $target
    if($existed) {
        $copy=Join-Path $backup ('mod\'+$relative)
        New-Item -ItemType Directory -Path (Split-Path -Parent $copy) -Force | Out-Null
        Copy-Item -LiteralPath $target -Destination $copy
    }
    $records+= [pscustomobject]@{relative=$relative; existed=$existed; sha256=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash}
}
$saveRoot=Join-Path $env:APPDATA 'EldenRing'
if(Test-Path -LiteralPath $saveRoot) {
    foreach($save in Get-ChildItem -LiteralPath $saveRoot -Recurse -File | Where-Object {$_.Name -match '\.sl2(\.bak)?$'}) {
        $copy=Join-Path $backup ('saves\'+$save.FullName.Substring($saveRoot.Length+1))
        New-Item -ItemType Directory -Path (Split-Path -Parent $copy) -Force | Out-Null
        Copy-Item -LiteralPath $save.FullName -Destination $copy
    }
}
if(Test-Path -LiteralPath (Join-Path $game 'CrimsonPoolState.ini')) {
    Copy-Item -LiteralPath (Join-Path $game 'CrimsonPoolState.ini') -Destination $backup
}
@{gameDir=$game;files=$records} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $backup 'install-manifest.json') -Encoding utf8
try {
    foreach($record in $records) {
        $target=Join-Path $mod $record.relative
        New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $source $record.relative) -Destination $target -Force
        if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne $record.sha256) { throw "Installation hash mismatch: $target" }
    }
}
catch {
    & (Join-Path $PSScriptRoot 'Restore.ps1') -Backup $backup
    throw
}
Copy-Item -LiteralPath (Join-Path $source 'verification.json') -Destination $backup
Write-Output "Installed $($records.Count) resource files; walls: $($report.wallCount). Great Rune activation requires the separate GreatRuneAlways.dll."
Write-Output "Backup: $backup"
