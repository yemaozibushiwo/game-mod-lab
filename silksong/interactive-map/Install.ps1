$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/../..").Path
$game='D:/SteamLibrary/steamapps/common/Hollow Knight Silksong'
$plugins=Join-Path $game 'BepInEx/plugins'
$configs=Join-Path $game 'BepInEx/config'
$source=Join-Path $root 'build/silksong/interactive-map/package/BepInEx/plugins/SilkSongMapInteractive.dll'
$zip=Join-Path $root 'build/silksong/interactive-map/InteractiveMap-1.1.6.zip'
if((Get-FileHash $zip).Hash -ne '95253B37FB47A7CEC5B9110F7789BF2FDBC6F9B2295E0E24DB39D374E0C40D64'){throw 'Package hash mismatch'}
if(Get-Process '*silksong*' -ErrorAction SilentlyContinue){throw 'Save and exit the game first'}
& "$PSScriptRoot/Verify-Interfaces.ps1"
if($LASTEXITCODE){throw 'Interface verification failed'}
& "$PSScriptRoot/Verify-Patches.ps1"
if($LASTEXITCODE){throw 'Patch verification failed'}
$backup=(Get-Content "$root/build/silksong/interactive-map/latest-backup.txt" -Raw).Trim()
if(!(Test-Path "$backup/original-files.json")){throw 'Backup missing'}
$old=(Resolve-Path "$plugins/dakusan").Path
if($old -ne [IO.Path]::GetFullPath("$plugins/dakusan")){throw 'Unexpected old plugin path'}
$unknown=@(Get-ChildItem $old -Recurse -Filter '*.dll' | Where-Object {$_.Name -notin @('PharloomAtlas.dll','SilkDev.dll')})
if($unknown.Count){throw 'Other Dakusan mods depend on this folder; preserve them separately first'}
$target=Join-Path $plugins 'NexusInteractiveMap'
if(Test-Path $target){throw 'Replacement already exists'}
$prior=@(Get-ChildItem $plugins -Recurse -File | Where-Object {!$_.FullName.StartsWith($old+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)} | ForEach-Object {[pscustomobject]@{Path=$_.FullName;Hash=(Get-FileHash $_.FullName).Hash}})
$disabled=Join-Path $backup 'disabled-dakusan'
if(Test-Path $disabled){throw 'Archive destination already exists'}
Move-Item -LiteralPath $old -Destination $disabled
try{
 New-Item -ItemType Directory -Path $target | Out-Null
 Copy-Item -LiteralPath $source -Destination "$target/SilkSongMapInteractive.dll"
 if((Get-FileHash $source).Hash -ne (Get-FileHash "$target/SilkSongMapInteractive.dll").Hash){throw 'Installed DLL differs'}
 foreach($file in $prior){if((Get-FileHash $file.Path).Hash -ne $file.Hash){throw "Existing plugin changed: $($file.Path)"}}
}catch{
 if(Test-Path $target){Move-Item -LiteralPath $target -Destination "$backup/failed-install"}
 Move-Item -LiteralPath $disabled -Destination $old
 throw
}
New-Item -ItemType Directory -Force "$backup/disabled-config" | Out-Null
foreach($name in @('com.dakusan.pharloomatlas.cfg','com.dakusan.silkdev.cfg')){
 if(Test-Path "$configs/$name"){Move-Item -LiteralPath "$configs/$name" -Destination "$backup/disabled-config/$name"}
}
$cfg="$configs/com.silksong.InteractiveMap.cfg"
if(!(Test-Path $cfg)){"[General]`nEnableMinimap = true" | Set-Content -LiteralPath $cfg -Encoding utf8}
$report=[ordered]@{Release='1.1.6';PluginMetadataVersion='1.0.0';Source='https://www.nexusmods.com/hollowknightsilksong/mods/420?tab=files&file_id=2045';ZipSHA256=(Get-FileHash $zip).Hash;InstalledDLLSHA256=(Get-FileHash "$target/SilkSongMapInteractive.dll").Hash;Disabled=$disabled;Backup=$backup;ExternalReferences=605;NamedHarmonyTargets=13;PreservedPluginFiles=$prior.Count;GameStarted=$false;RuntimeVerified=$false}
$report | ConvertTo-Json | Set-Content "$root/build/silksong/interactive-map/install-report.json" -Encoding utf8
$report | ConvertTo-Json
