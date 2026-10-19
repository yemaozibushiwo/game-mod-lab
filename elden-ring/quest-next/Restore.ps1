param([Parameter(Mandatory=$true)][string]$Backup)
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue) { throw 'Exit ELDEN RING first.' }
$folder=(Resolve-Path -LiteralPath $Backup).Path
$manifest=Get-Content -LiteralPath (Join-Path $folder 'install-manifest.json') -Raw | ConvertFrom-Json
$game=(Resolve-Path -LiteralPath $manifest.game).Path
foreach($record in $manifest.files) {
    if($record.relative -notin @('mods\erquestlog.dll','mods\questlog_lang\questlog_next.lang','mods\QuestNext-LICENSE.txt','mods\GreatRuneAlways.dll','mod\regulation.bin')) { throw 'Unexpected path in backup manifest.' }
    $target=Join-Path $game $record.relative
    if(-not(Test-Path -LiteralPath $target) -or (Get-FileHash -LiteralPath $target).Hash -ne $record.installed) { throw "File changed since install: $target" }
    if($record.existed -and (Get-FileHash -LiteralPath (Join-Path $folder $record.relative)).Hash -ne $record.before) { throw 'Backup was modified.' }
}
foreach($record in $manifest.files) {
    $target=Join-Path $game $record.relative
    if($record.existed) { Copy-Item -LiteralPath (Join-Path $folder $record.relative) -Destination $target -Force }
    else { Remove-Item -LiteralPath $target }
}
Write-Output "Restored $(@($manifest.files).Count) mod paths. Save snapshots were not restored."
