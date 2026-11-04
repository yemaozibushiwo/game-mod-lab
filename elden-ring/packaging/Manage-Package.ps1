param(
    [Parameter(Mandatory=$true)][string]$GameDirectory,
    [switch]$VerifyOnly,
    [string]$RestoreBackup
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest

function Hash([string]$Path) {
    if(Test-Path -LiteralPath $Path -PathType Leaf){
        $stream=[IO.File]::OpenRead($Path)
        $algorithm=[Security.Cryptography.SHA256]::Create()
        try {return [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-','')}
        finally {$stream.Dispose();$algorithm.Dispose()}
    }
    return $null
}
function Within([string]$Root,[string]$Relative) {
    if([IO.Path]::IsPathRooted($Relative) -or $Relative -match '(^|[\\/])\.\.([\\/]|$)|:'){throw "Unsafe relative path: $Relative"}
    $rootPath=[IO.Path]::GetFullPath($Root).TrimEnd('\','/')
    $path=[IO.Path]::GetFullPath((Join-Path $rootPath $Relative))
    if(-not $path.StartsWith($rootPath+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Path escaped root.'}
    $probe=$path
    while($probe -and $probe.Length -ge $rootPath.Length){
        if(Test-Path -LiteralPath $probe){
            if((Get-Item -LiteralPath $probe -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Reparse point is not supported: $probe"}
        }
        $probe=Split-Path $probe -Parent
    }
    return $path
}
function AssertStopped {
    if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Exit ELDEN RING normally first.'}
}
function CopyChecked([string]$From,[string]$To,[string]$Expected) {
    New-Item -ItemType Directory -Path (Split-Path $To -Parent) -Force | Out-Null
    Copy-Item -LiteralPath $From -Destination $To -Force
    if((Hash $To) -ne $Expected){throw "Copy verification failed: $To"}
}

$game=(Resolve-Path -LiteralPath $GameDirectory).Path
$exe=Within $game 'eldenring.exe'
if(-not(Test-Path -LiteralPath $exe -PathType Leaf)){throw 'Select the Game folder containing eldenring.exe.'}
$manifest=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'package.json') -Raw -Encoding UTF8 | ConvertFrom-Json
AssertStopped
$lock=$null
try {
    # Also respect the existing manager's exclusive lock.
    $lockPath=Within $game '.modlab\manager.lock'
    if(-not $VerifyOnly){
        New-Item -ItemType Directory -Path (Split-Path $lockPath -Parent) -Force | Out-Null
        $lock=[IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    }
    if($RestoreBackup){
        $backup=(Resolve-Path -LiteralPath $RestoreBackup).Path
        $receipt=Get-Content -LiteralPath (Join-Path $backup 'installation.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        if($receipt.id -ne $manifest.id -or $receipt.game -ne $game){throw 'Backup belongs to another package or game directory.'}
        foreach($f in $receipt.files){
            $target=Within $game $f.path
            if((Hash $target) -ne $f.installed){throw "Changed since installation; restore refused: $($f.path)"}
            if($f.before -and (Hash (Within $backup ('original/'+$f.path))) -ne $f.before){throw 'Backup hash mismatch.'}
        }
        if($VerifyOnly){Write-Output 'Restore preflight passed.';return}
        foreach($f in $receipt.files){
            AssertStopped
            $target=Within $game $f.path
            if((Hash $target) -ne $f.installed){throw 'Target changed during restore.'}
            if($f.before){CopyChecked (Within $backup ('original/'+$f.path)) $target $f.before}
            else {Remove-Item -LiteralPath $target}
        }
        Write-Output 'Restored package files. Saves and character state were not changed.'
        return
    }
    $stream=[IO.File]::OpenRead($exe)
    try {
        $reader=[IO.BinaryReader]::new($stream)
        $stream.Position=0x3c;$pe=$reader.ReadUInt32()
        $stream.Position=$pe+8;$stamp=$reader.ReadUInt32().ToString('X8')
        $stream.Position=$pe+24+56;$size=$reader.ReadUInt32().ToString('X8')
    } finally {$stream.Dispose()}
    if(($stamp+':'+$size) -notin @($manifest.builds)){throw 'Unsupported executable version.'}
    if($manifest.kind -eq 'resource'){
        $config=Get-Content -LiteralPath (Within $game 'config_eldenring.toml') -Raw
        $activeConfig=($config -split "`n" | Where-Object {$_ -notmatch '^\s*#'}) -join "`n"
        if($activeConfig -notmatch '\{\s*enabled\s*=\s*true\s*,\s*name\s*=\s*"[^"]*"\s*,\s*path\s*=\s*"mod"\s*\}'){
            throw 'Mod Engine 2 must have an enabled mod entry pointing to mod; see README.'
        }
        if($manifest.vanillaRegulation -and (Hash (Within $game 'regulation.bin')) -ne $manifest.vanillaRegulation){throw 'Vanilla regulation differs from this prepared package; rebuild before installing.'}
    }
    foreach($relative in $manifest.absent){
        if(Test-Path -LiteralPath (Within $game $relative)){throw "Conflicting plugin must be removed first: $relative"}
    }
    $changes=@()
    foreach($f in $manifest.files){
        $source=Within $PSScriptRoot ('Game/'+$f.path)
        if((Hash $source) -ne $f.sha256){throw "Package payload hash mismatch: $($f.path)"}
        $target=Within $game $f.path
        if($f.path -like 'mods/*.dll' -and (Test-Path -LiteralPath (Within $game ($f.path+'.modlab-disabled')))){
            throw 'A disabled copy exists in the mod manager; re-enable or remove that copy first.'
        }
        $before=Hash $target
        if($before -eq $f.sha256){continue}
        if($before -and $f.preserve){continue}
        if($before -and $f.path -like 'mod/*' -and $before -notin @($f.allowedExisting)){
            throw "Resource conflict requires merging: $($f.path)"
        }
        if(-not $before -and (Test-Path -LiteralPath $target)){throw "Destination is not a file: $target"}
        $changes+=@{path=$f.path;before=$before;installed=$f.sha256}
    }
    Write-Output ("Verified {0}: {1} payload files, {2} changes." -f $manifest.id,@($manifest.files).Count,$changes.Count)
    if($VerifyOnly){return}
    if($changes.Count -eq 0){Write-Output 'Already installed; existing settings preserved.';return}
    $backup=Within $game ('.modlab/packages/'+$manifest.id+'/'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $backup -Force | Out-Null
    foreach($f in $changes){
        if($f.before){CopyChecked (Within $game $f.path) (Within $backup ('original/'+$f.path)) $f.before}
    }
    @{id=$manifest.id;game=$game;files=@($changes)} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $backup 'installation.json') -Encoding UTF8
    $written=@()
    try {
        foreach($f in $changes){
            AssertStopped
            $target=Within $game $f.path
            if((Hash $target) -ne $f.before){throw 'Target changed during installation.'}
            $written+=,$f
            CopyChecked (Within $PSScriptRoot ('Game/'+$f.path)) $target $f.installed
        }
    } catch {
        foreach($f in $written){
            $target=Within $game $f.path
            if((Hash $target) -eq $f.before){continue}
            if($f.before){CopyChecked (Within $backup ('original/'+$f.path)) $target $f.before}
            elseif(Test-Path -LiteralPath $target){Remove-Item -LiteralPath $target}
        }
        throw
    }
    Write-Output "Installed. Restore backup: $backup"
    Write-Output 'Restart using your existing offline mod launcher. This checks files, not in-game behavior.'
} finally {if($lock){$lock.Dispose()}}
