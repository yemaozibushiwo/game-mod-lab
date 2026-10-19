$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/../..").Path
$game='D:/SteamLibrary/steamapps/common/Hollow Knight Silksong'
$plugins=Join-Path $game 'BepInEx/plugins'
$configs=Join-Path $game 'BepInEx/config'
$stage=Join-Path $root 'build/silksong/completionist-map/package/CompletionistMap'
$target=Join-Path $plugins 'CompletionistMap'
$old=Join-Path $plugins 'NexusInteractiveMap'
if(Get-Process '*silksong*' -ErrorAction SilentlyContinue){throw 'Game is running; save and exit first'}
if(Test-Path $target){throw 'CompletionistMap already installed'}
& "$PSScriptRoot/Verify-Interfaces.ps1"
if($LASTEXITCODE){throw 'Interface verification failed'}
& "$PSScriptRoot/Verify-Patches.ps1"
if($LASTEXITCODE){throw 'Patch verification failed'}
foreach($json in Get-ChildItem $stage -Filter '*.json'){$null=Get-Content $json.FullName -Raw | ConvertFrom-Json}
$backup=Join-Path $root ('build/silksong/completionist-map/backups/'+(Get-Date -Format 'yyyyMMddHHmmss'))
New-Item -ItemType Directory -Path $backup | Out-Null
Copy-Item -LiteralPath $configs -Destination "$backup/config" -Recurse
$saves=Join-Path $env:USERPROFILE 'AppData/LocalLow/Team Cherry/Hollow Knight Silksong'
if(Test-Path $saves){Copy-Item -LiteralPath $saves -Destination "$backup/saves" -Recurse}
$prior=@(Get-ChildItem $plugins -Recurse -File | ForEach-Object {[pscustomobject]@{Path=$_.FullName;Hash=(Get-FileHash $_.FullName).Hash}})
$prior | ConvertTo-Json | Set-Content "$backup/original-files.json" -Encoding utf8
$cfg=Join-Path $configs 'yorai.completionistmap.cfg'
$hadConfig=Test-Path $cfg
try{
 Copy-Item -LiteralPath $stage -Destination $target -Recurse
 @'
[General]
Area display limitation = All
Area display mode = Sketched

[Quality of life]
Scene map markers enabled = false
Scene map markers when entering scene = false
Allow player pins to be placed on the mouse cursor = false
Allow compass without items = false
Allow compass pin to animate = false
Allow map in abyss = false

[Debugging]
Allow teleporting = false
Ignore hide reasons = false
Show all map zone names = false
'@ | Set-Content -LiteralPath $cfg -Encoding utf8
 foreach($file in Get-ChildItem $stage -Recurse -File){
  $relative=$file.FullName.Substring($stage.Length+1)
  if((Get-FileHash $file.FullName).Hash -ne (Get-FileHash (Join-Path $target $relative)).Hash){throw "Installed file differs: $relative"}
 }
 foreach($file in $prior){if((Get-FileHash $file.Path).Hash -ne $file.Hash){throw "Existing plugin changed: $($file.Path)"}}
 if(Test-Path $old){
  $resolved=(Resolve-Path $old).Path
  if($resolved -ne [IO.Path]::GetFullPath($old)){throw 'Unexpected source path'}
  Move-Item -LiteralPath $resolved -Destination "$backup/disabled-NexusInteractiveMap"
 }
 $oldConfig=Join-Path $configs 'com.silksong.InteractiveMap.cfg'
 if(Test-Path $oldConfig){Move-Item -LiteralPath $oldConfig -Destination "$backup/com.silksong.InteractiveMap.cfg"}
}catch{
 if(Test-Path $target){Move-Item -LiteralPath $target -Destination "$backup/failed-install"}
 if(Test-Path "$backup/disabled-NexusInteractiveMap"){Move-Item -LiteralPath "$backup/disabled-NexusInteractiveMap" -Destination $old}
 if(Test-Path "$backup/com.silksong.InteractiveMap.cfg"){Move-Item -LiteralPath "$backup/com.silksong.InteractiveMap.cfg" -Destination $configs}
 if($hadConfig){Copy-Item -LiteralPath "$backup/config/yorai.completionistmap.cfg" -Destination $cfg -Force}else{if(Test-Path $cfg){Remove-Item -LiteralPath $cfg}}
 throw
}
$report=[ordered]@{Version='1.0.3';Source='https://thunderstore.io/package/download/Yoraiz0r/Completionist_Map/1.0.3/';ZipSHA256=(Get-FileHash "$root/build/silksong/completionist-map/Completionist_Map-1.0.3.zip").Hash;DLLSHA256=(Get-FileHash "$target/CompletionistMapMod.dll").Hash;InstalledFiles=@(Get-ChildItem $target -Recurse -File).Count;Backup=$backup;ExternalReferences=492;NamedPatchTargetsChecked=16;PreservedFilesChecked=$prior.Count;GameStarted=$false;RuntimeVerified=$false}
$report | ConvertTo-Json | Set-Content "$root/build/silksong/completionist-map/install-report.json" -Encoding utf8
$report | ConvertTo-Json
