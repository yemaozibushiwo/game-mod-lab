param([string]$GameDirectory='D:\SteamLibrary\steamapps\common\ELDEN RING\Game')
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Exit ELDEN RING normally before installation.'}
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$source=Join-Path $repo 'dist\elden-ring\WeaponBuildSort.dll'
$verification=Join-Path $repo 'dist\elden-ring\weapon-build-sort\verification.json'
$report=Get-Content -LiteralPath $verification -Raw | ConvertFrom-Json
if((Get-FileHash -LiteralPath $source).Hash -ne $report.outputSha256){throw 'Prepared DLL hash mismatch.'}
$game=[IO.Path]::GetFullPath($GameDirectory)
$stream=[IO.File]::OpenRead((Join-Path $game 'eldenring.exe'))
try {
 $reader=[IO.BinaryReader]::new($stream)
 $stream.Position=0x3c; $pe=$reader.ReadUInt32()
 $stream.Position=$pe+8; $timestamp=$reader.ReadUInt32()
 $stream.Position=$pe+24+56; $imageSize=$reader.ReadUInt32()
 if(-not(($timestamp -eq 0x6A96B418 -and $imageSize -eq 0x05E0DA00) -or ($timestamp -eq 0x6AABF7E7 -and $imageSize -eq 0x05DFD600))){throw 'Unsupported game executable.'}
} finally {$stream.Dispose()}
if(!(Test-Path -LiteralPath (Join-Path $game 'mod_loader_config.ini'))){throw 'Existing Elden Mod Loader configuration is missing.'}
$destination=Join-Path $game 'mods\WeaponBuildSort.dll'
$hadOriginal=Test-Path -LiteralPath $destination
$backup=Join-Path $game ('mod-backups\weapon-build-sort-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $backup | Out-Null
Copy-Item -LiteralPath $verification -Destination (Join-Path $backup 'verification.json')
if($hadOriginal){Copy-Item -LiteralPath $destination -Destination (Join-Path $backup 'WeaponBuildSort.dll.original')}
$resources=@('mod\regulation.bin','mod\msg\zhocn\item_dlc02.msgbnd.dcx','mod\msg\zhocn\menu_dlc02.msgbnd.dcx','mod_loader_config.ini','config_eldenring.toml')
$before=@{}
foreach($name in $resources){
 $path=Join-Path $game $name
 if(Test-Path -LiteralPath $path){$before[$name]=(Get-FileHash -LiteralPath $path).Hash}
}
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Game started; DLL was not installed.'}
New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
$temporary=Join-Path (Split-Path $destination) ('WeaponBuildSort-'+[guid]::NewGuid().ToString('N')+'.tmp')
try {
 Copy-Item -LiteralPath $source -Destination $temporary
 if((Get-FileHash -LiteralPath $temporary).Hash -ne $report.outputSha256){throw 'Staged DLL verification failed.'}
 if($hadOriginal){[IO.File]::Replace($temporary,$destination,(Join-Path $backup 'WeaponBuildSort.dll.replaced'))}
 else{[IO.File]::Move($temporary,$destination)}
 if((Get-FileHash -LiteralPath $destination).Hash -ne $report.outputSha256){throw 'Installed DLL verification failed.'}
} finally {if(Test-Path -LiteralPath $temporary){Remove-Item -LiteralPath $temporary}}
foreach($name in $before.Keys){if((Get-FileHash -LiteralPath (Join-Path $game $name)).Hash -ne $before[$name]){throw "Unrelated resource changed: $name"}}
@{gameDirectory=$game;installedPath=$destination;installedSha256=$report.outputSha256;hadOriginal=$hadOriginal;resources=$before} |
 ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $backup 'installation.json') -Encoding utf8
Write-Output 'Installed WeaponBuildSort; DLL hash and unchanged game resources verified. In-game validation pending.'
Write-Output "Backup: $backup"
