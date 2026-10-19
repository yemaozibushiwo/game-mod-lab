param(
    [string]$GameDirectory='D:\SteamLibrary\steamapps\common\ELDEN RING\Game',
    [string]$WallBackup='D:\EldenRing-Save-Recovery\2026-10-02-131845-before-rune-wall-qol',
    [string]$JumpBackup='D:\EldenRing-Save-Recovery\2026-10-02-222445-before-player-air-jump'
)
$ErrorActionPreference='Stop'
$repo=Split-Path $PSScriptRoot -Parent
$game=(Resolve-Path -LiteralPath $GameDirectory).Path
if(-not(Test-Path -LiteralPath (Join-Path $game 'eldenring.exe'))){throw 'Select the game EXE directory.'}
$profileRoot=Join-Path $game '.modlab\profiles'

function RegisterProfile([string]$Id, $Specs) {
    $manifest=Join-Path $profileRoot ($Id+'.json')
    if(Test-Path -LiteralPath $manifest){Write-Output "Already registered; preserved: $Id";return}
    $staging=Join-Path $game ('.modlab\prepare-'+[guid]::NewGuid().ToString('N'))
    $snapshotRelative='.modlab\snapshots\'+$Id
    $snapshot=Join-Path $game $snapshotRelative
    if(Test-Path -LiteralPath $snapshot){throw "Unregistered snapshot exists; inspect before retrying: $snapshot"}
    New-Item -ItemType Directory -Path $staging -Force | Out-Null
    $records=@()
    foreach($spec in $Specs){
        $target=Join-Path $game $spec.Relative
        $hash=(Get-FileHash -LiteralPath $target).Hash
        if($hash -ne $spec.Expected){throw "Installed file differs from verified build: $target"}
        $index=$records.Count
        $on=Join-Path $staging ("$index.on")
        Copy-Item -LiteralPath $target -Destination $on
        if((Get-FileHash -LiteralPath $on).Hash -ne $hash){throw 'Snapshot copy failed.'}
        $offFile=$null;$offHash=$null
        if($spec.Original){
            $offHash=(Get-FileHash -LiteralPath $spec.Original).Hash
            Copy-Item -LiteralPath $spec.Original -Destination (Join-Path $staging ("$index.off"))
            if((Get-FileHash -LiteralPath (Join-Path $staging ("$index.off"))).Hash -ne $offHash){throw 'Baseline copy failed.'}
            $offFile=$snapshotRelative+"\$index.off"
        }
        $records+=@{Relative=$spec.Relative;OnHash=$hash;OffHash=$offHash;OnFile=$snapshotRelative+"\$index.on";OffFile=$offFile}
    }
    foreach($record in $records){
        if((Get-FileHash -LiteralPath (Join-Path $game $record.Relative)).Hash -ne $record.OnHash){throw 'Installed resource changed during snapshot preparation.'}
    }
    New-Item -ItemType Directory -Path (Split-Path $snapshot -Parent),$profileRoot -Force | Out-Null
    # Both locations are under the checked game directory; only newly created staging is moved.
    Move-Item -LiteralPath $staging -Destination $snapshot
    @{Id=$Id;Files=@($records)} | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifest -Encoding UTF8
    Write-Output "Registered verified resource profile: $Id ($($records.Count) files)"
}

if(-not(Test-Path -LiteralPath (Join-Path $profileRoot 'key-loot-map.json'))){
    $active=Join-Path $game 'mod\regulation.bin'
    $vanilla=Join-Path $game 'regulation.bin'
    & dotnet run --no-restore --verbosity quiet --project (Join-Path $repo 'elden-ring\native-map-param-merge\MergeNativeMap.csproj') -- --verify-map-only $active $vanilla
    if($LASTEXITCODE -ne 0){throw 'Map-only regulation verification failed; no map profile registered.'}
    RegisterProfile 'key-loot-map' @(@{Relative='mod\regulation.bin';Expected=(Get-FileHash -LiteralPath $active).Hash;Original=$vanilla})
}

if(-not(Test-Path -LiteralPath (Join-Path $profileRoot 'wall-hints.json'))){
    $manifest=Get-Content -LiteralPath (Join-Path $WallBackup 'install-manifest.json') -Raw | ConvertFrom-Json
    if([IO.Path]::GetFullPath($manifest.gameDir) -ne $game){throw 'Wall backup belongs to a different game directory.'}
    $specs=@()
    foreach($record in $manifest.files){
        if($record.relative -eq 'regulation.bin'){continue}
        if($record.relative -notmatch '^(event|asset)\\' -or $record.relative -match '\.\.') {throw 'Unexpected wall manifest path.'}
        $original=$null
        if($record.existed){$original=Join-Path $WallBackup ('mod\'+$record.relative)}
        $specs+=@{Relative='mod\'+$record.relative;Expected=$record.sha256;Original=$original}
    }
    if($specs.Count -ne 18){throw 'Expected verified 18-file wall resource set.'}
    RegisterProfile 'wall-hints' $specs
}

if(-not(Test-Path -LiteralPath (Join-Path $profileRoot 'player-air-jump.json'))){
    $report=Get-Content -LiteralPath (Join-Path $repo 'dist\elden-ring\player-air-jump\verification.json') -Raw | ConvertFrom-Json
    $installed=Get-Content -LiteralPath (Join-Path $JumpBackup 'installation.json') -Raw | ConvertFrom-Json
    if([IO.Path]::GetFullPath($installed.gameDirectory) -ne $game){throw 'Jump backup belongs to a different game directory.'}
    $original=$null
    if($installed.hadOriginal){$original=Join-Path $JumpBackup 'c0000.hks.original'}
    RegisterProfile 'player-air-jump' @(@{Relative='mod\action\script\c0000.hks';Expected=$report.outputSha256;Original=$original})
}
Write-Output 'Prepared local snapshots only; game files and saves were not changed.'
