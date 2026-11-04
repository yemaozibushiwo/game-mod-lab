param([string]$GameDirectory='D:\SteamLibrary\steamapps\common\ELDEN RING\Game')
$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$game=[IO.Path]::GetFullPath($GameDirectory)
$source=Join-Path $repo 'dist\elden-ring\InfiniteLarvalTears.dll'
$report=Get-Content -LiteralPath (Join-Path $repo 'dist\elden-ring\infinite-larval-tears\verification.json') -Raw | ConvertFrom-Json
if((Get-FileHash -LiteralPath $source).Hash -ne $report.outputSha256){throw 'Prepared DLL hash mismatch.'}
if(!(Test-Path -LiteralPath (Join-Path $game 'mod_loader_config.ini'))){throw 'Install Elden Mod Loader first.'}
$stream=[IO.File]::OpenRead((Join-Path $game 'eldenring.exe'))
try{
    $reader=[IO.BinaryReader]::new($stream)
    $stream.Position=0x3c;$pe=$reader.ReadUInt32()
    $stream.Position=$pe+8;$timestamp=$reader.ReadUInt32()
    $stream.Position=$pe+24+56;$imageSize=$reader.ReadUInt32()
    if(-not(($timestamp -eq 0x6A96B418 -and $imageSize -eq 0x05E0DA00) -or ($timestamp -eq 0x6AABF7E7 -and $imageSize -eq 0x05DFD600))){throw 'Unsupported game executable.'}
}finally{$stream.Dispose()}
$destination=Join-Path $game 'mods\InfiniteLarvalTears.dll'
if(Test-Path -LiteralPath ($destination+'.modlab-disabled')){throw 'A disabled copy already exists; review before installing.'}
if(Test-Path -LiteralPath $destination){
    if((Get-FileHash -LiteralPath $destination).Hash -eq $report.outputSha256){Write-Output 'Matching DLL already installed.';return}
    throw 'A different DLL already exists; preserve it before replacing.'
}
New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
# CreateNew cannot overwrite a DLL that appeared since the check. A new, unloaded
# DLL may be placed while the game is running; it is picked up on the next launch.
$sourceStream=[IO.File]::OpenRead($source)
try{
    $destinationStream=[IO.File]::Open($destination,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$sourceStream.CopyTo($destinationStream)}finally{$destinationStream.Dispose()}
}finally{$sourceStream.Dispose()}
if((Get-FileHash -LiteralPath $destination).Hash -ne $report.outputSha256){throw 'Installed DLL hash mismatch.'}
Write-Output "Installed and hash-verified: $destination"
Write-Output 'Restart via your existing mod loader to activate. Game resources and saves were not modified.'
