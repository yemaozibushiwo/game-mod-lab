param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
if(Get-Process -Name '*Silksong*' -ErrorAction SilentlyContinue){throw '请保存并正常退出游戏。'}
& "$PSScriptRoot/../nexus-map-mods/Verify-Interfaces.ps1" -GamePath $GamePath -PluginFiles 'RebirthAnywhere/BepInEx/plugins/RebirthAnywhere.dll'
$stage=(Resolve-Path "$PSScriptRoot/../../build/silksong/nexus").Path
$source=Join-Path $stage 'RebirthAnywhere/BepInEx/plugins/RebirthAnywhere.dll'
$stamp=Get-Date -Format yyyyMMddHHmmss
$backup=Join-Path $stage "rebirth-backup/$stamp"
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$saveRoot=Join-Path $env:USERPROFILE 'AppData/LocalLow/Team Cherry/Hollow Knight Silksong'
foreach($file in Get-ChildItem -LiteralPath $saveRoot -Recurse -File -Filter '*.dat*'){
 $relative=$file.FullName.Substring($saveRoot.Length).TrimStart('\')
 $dest=Join-Path $backup "saves/$relative"
 New-Item -ItemType Directory -Path (Split-Path $dest) -Force | Out-Null
 Copy-Item -LiteralPath $file.FullName -Destination $dest
}
$target=Join-Path $GamePath 'BepInEx/plugins/NexusMapMods/RebirthAnywhere.dll'
$config=Join-Path $GamePath 'BepInEx/config/silksong.mod.RebirthAnywhere.cfg'
foreach($path in @($target,$config)){
 if(Test-Path -LiteralPath $path){Copy-Item -LiteralPath $path -Destination (Join-Path $backup (Split-Path $path -Leaf))}
}
New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
Copy-Item -LiteralPath $source -Destination $target -Force
"[General]`r`nEnableModFeature = true`r`n" | Set-Content -LiteralPath $config -Encoding UTF8
if((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $target).Hash){throw 'DLL hash mismatch'}
Write-Host "Installed original RebirthAnywhere 1.0.7. Backup: $backup"
