param([string]$GameDirectory='D:\SteamLibrary\steamapps\common\ELDEN RING\Game')
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Exit ELDEN RING normally before installation.'}
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$source=Join-Path $repo 'dist\elden-ring\AutoSmithStones.dll'
$verification=Join-Path $repo 'dist\elden-ring\auto-smith-stones\verification.json'
$report=Get-Content -LiteralPath $verification -Raw | ConvertFrom-Json
if((Get-FileHash -LiteralPath $source).Hash -ne $report.outputSha256){throw 'Prepared DLL hash mismatch.'}
$game=[IO.Path]::GetFullPath($GameDirectory)
$stream=[IO.File]::OpenRead((Join-Path $game 'eldenring.exe'))
try{
 $reader=[IO.BinaryReader]::new($stream)
 $stream.Position=0x3c; $pe=$reader.ReadUInt32()
 $stream.Position=$pe+8; $timestamp=$reader.ReadUInt32()
 $stream.Position=$pe+24+56; $imageSize=$reader.ReadUInt32()
 if(-not(($timestamp -eq 0x6A96B418 -and $imageSize -eq 0x05E0DA00) -or ($timestamp -eq 0x6AABF7E7 -and $imageSize -eq 0x05DFD600))){throw 'Unsupported game executable.'}
}finally{$stream.Dispose()}
if(!(Test-Path -LiteralPath (Join-Path $game 'mod_loader_config.ini'))){throw 'Existing Elden Mod Loader configuration is missing.'}
$destination=Join-Path $game 'mods\AutoSmithStones.dll'
$hadOriginal=Test-Path -LiteralPath $destination
$known=@($report.outputSha256,'E583AD8A06E13AAE7D4EF2869ECD828C2ED7D119ABB83022C2AB2ECC6D0D86F8')
if($hadOriginal -and (Get-FileHash -LiteralPath $destination).Hash -notin $known){throw 'Existing AutoSmithStones DLL differs; preserve and review before replacing.'}
$backup=Join-Path 'D:\EldenRing-Save-Recovery' ((Get-Date -Format 'yyyy-MM-dd-HHmmss')+'-before-auto-smith-stones')
New-Item -ItemType Directory -Path $backup | Out-Null
Copy-Item -LiteralPath $verification -Destination (Join-Path $backup 'verification.json')
foreach($name in @('config_eldenring.toml','mod_loader_config.ini','CrimsonPoolState.ini')){
 $path=Join-Path $game $name
 if(Test-Path -LiteralPath $path){Copy-Item -LiteralPath $path -Destination $backup}
}
if($hadOriginal){Copy-Item -LiteralPath $destination -Destination (Join-Path $backup 'AutoSmithStones.dll.original')}
$saveRoot=Join-Path $env:APPDATA 'EldenRing'; $saveFolder=(Get-ChildItem -LiteralPath $saveRoot -Directory -ErrorAction SilentlyContinue | Where-Object {$_.Name -match '^\d+$'} | Select-Object -First 1 -ExpandProperty FullName); if(-not $saveFolder){$saveFolder=Join-Path $saveRoot '<SteamID64>'}
$hashes=@{}
foreach($name in @('ER0000.sl2','ER0000.sl2.bak')){
 $path=Join-Path $saveFolder $name
 if(Test-Path -LiteralPath $path){
  $hash=(Get-FileHash -LiteralPath $path).Hash
  Copy-Item -LiteralPath $path -Destination (Join-Path $backup $name)
  if((Get-FileHash -LiteralPath (Join-Path $backup $name)).Hash -ne $hash){throw 'Save backup verification failed.'}
  $hashes[$name]=$hash
 }
}
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Game started; DLL was not installed.'}
New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
try{
 Copy-Item -LiteralPath $source -Destination $destination -Force
 if((Get-FileHash -LiteralPath $destination).Hash -ne $report.outputSha256){throw 'Installed DLL verification failed.'}
}catch{
 if($hadOriginal){Copy-Item -LiteralPath (Join-Path $backup 'AutoSmithStones.dll.original') -Destination $destination -Force}
 elseif(Test-Path -LiteralPath $destination){Remove-Item -LiteralPath $destination}
 throw
}
foreach($name in $hashes.Keys){
 if((Get-FileHash -LiteralPath (Join-Path $saveFolder $name)).Hash -ne $hashes[$name]){throw 'Save changed during installation.'}
}
@{gameDirectory=$game;installedPath=$destination;installedSha256=$report.outputSha256;hadOriginal=$hadOriginal;savesUnchanged=$true} |
 ConvertTo-Json | Set-Content -LiteralPath (Join-Path $backup 'installation.json') -Encoding utf8
Write-Output 'Installed AutoSmithStones; hashes and unchanged saves verified. Native behavior still needs game validation.'
Write-Output "Backup: $backup"
