param([string]$GameDirectory='D:\SteamLibrary\steamapps\common\ELDEN RING\Game')
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Exit ELDEN RING normally before installation.'}
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$source=Join-Path $repo 'dist\elden-ring\player-air-jump\action\script\c0000.hks'
$verification=Join-Path $repo 'dist\elden-ring\player-air-jump\verification.json'
$report=Get-Content -LiteralPath $verification -Raw | ConvertFrom-Json
if((Get-FileHash -LiteralPath $source).Hash -ne $report.outputSha256){throw 'Prepared HKS hash mismatch.'}
$game=[IO.Path]::GetFullPath($GameDirectory)
$exe=Join-Path $game 'eldenring.exe'
$stream=[IO.File]::OpenRead($exe)
try{
 $reader=[IO.BinaryReader]::new($stream)
 $stream.Position=0x3c; $pe=$reader.ReadUInt32()
 $stream.Position=$pe+8; $timestamp=$reader.ReadUInt32()
 $stream.Position=$pe+24+56; $imageSize=$reader.ReadUInt32()
 if(-not(($timestamp -eq 0x6A96B418 -and $imageSize -eq 0x05E0DA00) -or ($timestamp -eq 0x6AABF7E7 -and $imageSize -eq 0x05DFD600))){throw 'Unsupported game executable.'}
}finally{$stream.Dispose()}
$config=Get-Content -LiteralPath (Join-Path $game 'config_eldenring.toml') -Raw
if($config -notmatch 'path\s*=\s*"mod"'){throw 'Existing Mod Engine configuration must load the mod folder.'}
$destination=Join-Path $game 'mod\action\script\c0000.hks'
$hadOriginal=Test-Path -LiteralPath $destination
$known=@($report.outputSha256,'6419E0003E76258BAEE07076549CC541125F18B4F0015254B45A347661A8C60D')
if($hadOriginal -and (Get-FileHash -LiteralPath $destination).Hash -notin $known){throw 'An existing player HKS needs merging before installation.'}
$backup=Join-Path 'D:\EldenRing-Save-Recovery' ((Get-Date -Format 'yyyy-MM-dd-HHmmss')+'-before-player-air-jump')
New-Item -ItemType Directory -Path $backup | Out-Null
Copy-Item -LiteralPath $verification -Destination (Join-Path $backup 'verification.json')
Copy-Item -LiteralPath (Join-Path $game 'config_eldenring.toml') -Destination $backup
if($hadOriginal){Copy-Item -LiteralPath $destination -Destination (Join-Path $backup 'c0000.hks.original')}
$saveRoot=Join-Path $env:APPDATA 'EldenRing'; $saveFolder=(Get-ChildItem -LiteralPath $saveRoot -Directory -ErrorAction SilentlyContinue | Where-Object {$_.Name -match '^\d+$'} | Select-Object -First 1 -ExpandProperty FullName); if(-not $saveFolder){$saveFolder=Join-Path $saveRoot '<SteamID64>'}
$saveHashes=@{}
foreach($name in @('ER0000.sl2','ER0000.sl2.bak')){
 $path=Join-Path $saveFolder $name
 if(Test-Path -LiteralPath $path){
  $hash=(Get-FileHash -LiteralPath $path).Hash
  Copy-Item -LiteralPath $path -Destination (Join-Path $backup $name)
  if((Get-FileHash -LiteralPath (Join-Path $backup $name)).Hash -ne $hash){throw 'Save backup verification failed.'}
  $saveHashes[$name]=$hash
 }
}
$state=Join-Path $game 'CrimsonPoolState.ini'
if(Test-Path -LiteralPath $state){Copy-Item -LiteralPath $state -Destination $backup}
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Game started; script was not installed.'}
New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
try{
 Copy-Item -LiteralPath $source -Destination $destination -Force
 if((Get-FileHash -LiteralPath $destination).Hash -ne $report.outputSha256){throw 'Installed HKS verification failed.'}
}catch{
 if($hadOriginal){Copy-Item -LiteralPath (Join-Path $backup 'c0000.hks.original') -Destination $destination -Force}
 elseif(Test-Path -LiteralPath $destination){Remove-Item -LiteralPath $destination}
 throw
}
foreach($name in $saveHashes.Keys){
 if((Get-FileHash -LiteralPath (Join-Path $saveFolder $name)).Hash -ne $saveHashes[$name]){throw 'Save changed during script installation.'}
}
@{gameDirectory=$game; installedPath=$destination; installedSha256=$report.outputSha256; hadOriginal=$hadOriginal; savesUnchanged=$true} |
 ConvertTo-Json | Set-Content -LiteralPath (Join-Path $backup 'installation.json') -Encoding utf8
Write-Output 'Installed revised player air-jump script; file hash and unchanged saves verified. In-game jump behavior still needs validation.'
Write-Output "Backup: $backup"
