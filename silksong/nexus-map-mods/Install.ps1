param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
if(Get-Process -Name '*Silksong*' -ErrorAction SilentlyContinue){throw '请保存并正常退出游戏后安装。'}
& "$PSScriptRoot/Verify-Interfaces.ps1" -GamePath $GamePath
$stage=(Resolve-Path "$PSScriptRoot/../../build/silksong/nexus").Path
$stamp=Get-Date -Format yyyyMMddHHmmss
$backup=Join-Path $stage "install-backup/$stamp"
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$saveRoot=Join-Path $env:USERPROFILE 'AppData/LocalLow/Team Cherry/Hollow Knight Silksong'
if(Test-Path -LiteralPath $saveRoot){
 foreach($save in Get-ChildItem -LiteralPath $saveRoot -Recurse -File -Filter '*.dat*'){
  $relative=$save.FullName.Substring($saveRoot.Length).TrimStart('\')
  $target=Join-Path $backup "saves/$relative"
  New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
  Copy-Item -LiteralPath $save.FullName -Destination $target
 }
}
$changes=[System.Collections.Generic.List[object]]::new()
# Retire only the old Benchwarp payloads recorded by this workspace. Keep loader core intact.
$packages=Get-Content "$PSScriptRoot/../bench-warp/packages.lock.json" -Raw | ConvertFrom-Json
foreach($package in $packages){
 if($package.folder -eq 'BepInExPack'){continue}
 foreach($file in $package.files){
  if(!$file.target.EndsWith('.dll')){continue}
  $path=Join-Path $GamePath $file.target
  if(!(Test-Path -LiteralPath $path)){continue}
  if((Get-FileHash -LiteralPath $path).Hash -ne $file.sha256){throw "Payload changed, refusing automatic retirement: $path"}
 }
}
foreach($package in $packages){
 if($package.folder -eq 'BepInExPack'){continue}
 foreach($file in $package.files){
  if(!$file.target.EndsWith('.dll')){continue}
  $path=Join-Path $GamePath $file.target
  if(Test-Path -LiteralPath $path){
   $disabled="$path.$stamp.disabled"
   Move-Item -LiteralPath $path -Destination $disabled
   $changes.Add(@{original=$path;disabled=$disabled})
  }
 }
}
foreach($old in @('ModLabMapBenchWarp/SilksongMapBenchWarp.dll','ModLabRealtimeQuill/SilksongRealtimeQuill.dll')){
 $path=Join-Path $GamePath "BepInEx/plugins/$old"
 if(Test-Path -LiteralPath $path){
  Move-Item -LiteralPath $path -Destination "$path.$stamp.disabled"
  $changes.Add(@{original=$path;disabled="$path.$stamp.disabled"})
 }
}
$changes | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $backup 'retired-files.json') -Encoding UTF8
foreach($name in @('BonfireTeleport','BetterMap')){
 $source=Join-Path $stage "$name/BepInEx/plugins/$name.dll"
 $target=Join-Path $GamePath "BepInEx/plugins/NexusMapMods/$name.dll"
 New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
 if(Test-Path -LiteralPath $target){Copy-Item -LiteralPath $target -Destination (Join-Path $backup "$name.dll")}
 Copy-Item -LiteralPath $source -Destination $target -Force
 if((Get-FileHash -LiteralPath $target).Hash -ne (Get-FileHash -LiteralPath $source).Hash){throw 'Installed hash mismatch'}
}
$configs=@{
 'silksong.mod.BonfireTeleport.cfg'="[General]`r`nRequireBenchForTeleport = false`r`nRequireSafeAreasForTeleport = false`r`nResetSceneMusicOnTeleport = true`r`n"
 'silksong.mod.BetterMap.cfg'="[General]`r`nAutoUnlockAreaMaps = false`r`nAutoUpdateSceneMaps = true`r`nDisplayVisitedScenesOnly = false`r`nUnlockFullMapFeatures = false`r`nPersistentCompassEffect = false`r`n"
}
foreach($name in $configs.Keys){
 $path=Join-Path $GamePath "BepInEx/config/$name"
 if(Test-Path -LiteralPath $path){Copy-Item -LiteralPath $path -Destination (Join-Path $backup $name)}
 $configs[$name] | Set-Content -LiteralPath $path -Encoding UTF8
}
Write-Host "Installed original Nexus DLLs; save/config backup: $backup"
