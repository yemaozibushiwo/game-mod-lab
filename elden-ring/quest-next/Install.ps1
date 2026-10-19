param(
    [string]$GameDir='D:\SteamLibrary\steamapps\common\ELDEN RING\Game',
    [string]$BuiltQuest,
    [string]$RuneDll,
    [string]$OriginalRegulation='D:\EldenRing-Save-Recovery\2026-10-02-131845-before-rune-wall-qol\mod\regulation.bin',
    [string]$ExpectedCurrentRegulation='B4E4953FE81F898575CDAA568B260422A8F972F09F3DB6C608EF12C024748C27',
    [string]$BackupRoot='D:\EldenRing-Save-Recovery',
    [switch]$QuestOnly
)
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue) { throw 'Normally exit ELDEN RING before replacing its loaded Quest Log DLL.' }
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
if(-not $BuiltQuest) { $BuiltQuest=Join-Path $root 'dist\elden-ring\quest-next' }
$game=(Resolve-Path -LiteralPath $GameDir).Path
$quest=(Resolve-Path -LiteralPath $BuiltQuest).Path
$manifest=Get-Content -LiteralPath (Join-Path $quest 'manifest.json') -Raw | ConvertFrom-Json
if(@($manifest.PSObject.Properties).Count -ne 34) { throw 'Expected complete 34-quest build.' }
$sources=[ordered]@{
    'mods\erquestlog.dll'=(Join-Path $quest 'erquestlog.dll')
    'mods\questlog_lang\questlog_next.lang'=(Join-Path $quest 'questlog_next.lang')
    'mods\QuestNext-LICENSE.txt'=(Join-Path $quest 'QuestNext-LICENSE.txt')
}
if($QuestOnly) {
    foreach($property in $manifest.PSObject.Properties) {
        if(-not $property.Value[0].terminal) { throw 'Quest-only update requires the completion-filter build.' }
    }
    $targetDll=Join-Path $game 'mods\erquestlog.dll'
    if(Test-Path -LiteralPath $targetDll) {
        $known=@('4C7A812CBDB0E39B91C8A03008425FA0DBEA7BFC2C78DA4D033460BAAF885C26', (Get-FileHash -LiteralPath $sources['mods\erquestlog.dll']).Hash)
        if((Get-FileHash -LiteralPath $targetDll).Hash -notin $known) { throw 'Quest Log DLL changed; inspect it before replacing another build.' }
    }
} else {
    if(-not $RuneDll) { $RuneDll=Join-Path $root 'dist\elden-ring\GreatRuneAlways.dll' }
    $reg=(Resolve-Path -LiteralPath $OriginalRegulation).Path
    $activeReg=Join-Path $game 'mod\regulation.bin'
    if((Get-FileHash -LiteralPath $activeReg).Hash -ne $ExpectedCurrentRegulation) { throw 'Active regulation changed; refusing to restore over other edits.' }
    $oldReport=Get-Content -LiteralPath (Join-Path (Split-Path (Split-Path $reg -Parent) -Parent) 'verification.json') -Raw | ConvertFrom-Json
    if((Get-FileHash -LiteralPath $reg).Hash -ne $oldReport.sourceRegulationSha256) { throw 'Original regulation backup does not match its verified source.' }
    $sources['mods\GreatRuneAlways.dll']=$RuneDll
    $sources['mod\regulation.bin']=$reg
}
foreach($path in $sources.Values) { if(-not(Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing build file: $path" } }
$suffix=if($QuestOnly) { '-before-quest-next-completion-filter' } else { '-before-quest-next-rune-fix' }
$backup=Join-Path ([IO.Path]::GetFullPath($BackupRoot)) ((Get-Date -Format 'yyyy-MM-dd-HHmmss')+$suffix)
New-Item -ItemType Directory -Path $backup | Out-Null
$records=@()
foreach($relative in $sources.Keys) {
    $target=Join-Path $game $relative
    $existed=Test-Path -LiteralPath $target
    $before=$null
    if($existed) {
        $copy=Join-Path $backup $relative
        New-Item -ItemType Directory -Path (Split-Path $copy -Parent) -Force | Out-Null
        Copy-Item -LiteralPath $target -Destination $copy
        $before=(Get-FileHash -LiteralPath $copy).Hash
    }
    $records+=[pscustomobject]@{relative=$relative;existed=$existed;before=$before;installed=(Get-FileHash -LiteralPath $sources[$relative]).Hash}
}
$saves=Join-Path $env:APPDATA 'EldenRing'
if(Test-Path -LiteralPath $saves) {
    foreach($file in Get-ChildItem -LiteralPath $saves -Recurse -File | Where-Object { $_.Name -match '\.sl2(\.bak)?$' }) {
        $copy=Join-Path $backup ('saves\'+$file.FullName.Substring($saves.Length+1))
        New-Item -ItemType Directory -Path (Split-Path $copy -Parent) -Force | Out-Null
        Copy-Item -LiteralPath $file.FullName -Destination $copy
    }
}
$crimson=Join-Path $game 'CrimsonPoolState.ini'
if(Test-Path -LiteralPath $crimson) { Copy-Item -LiteralPath $crimson -Destination $backup }
[pscustomobject]@{game=$game;files=$records} | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $backup 'install-manifest.json') -Encoding utf8
try {
    foreach($record in $records) {
        $target=Join-Path $game $record.relative
        New-Item -ItemType Directory -Path (Split-Path $target -Parent) -Force | Out-Null
        Copy-Item -LiteralPath $sources[$record.relative] -Destination $target -Force
        if((Get-FileHash -LiteralPath $target).Hash -ne $record.installed) { throw "Verification failed: $target" }
    }
} catch {
    foreach($record in $records) {
        $target=Join-Path $game $record.relative
        if($record.existed) { Copy-Item -LiteralPath (Join-Path $backup $record.relative) -Destination $target -Force }
        elseif(Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target }
    }
    throw
}
if($QuestOnly) { Write-Output 'Updated only the three Quest Next mod paths (34 quests with terminal filtering).' }
else { Write-Output 'Installed Quest Next (34 quests), GreatRuneAlways, and restored only the regulation from before the ineffective rune-reference patch. Wall event/model files are preserved.' }
Write-Output "Backup: $backup"
