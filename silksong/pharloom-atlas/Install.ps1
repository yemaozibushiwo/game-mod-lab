param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/../..").Path
$stage=Join-Path $root 'build/silksong/nexus/PharloomAtlas/dakusan'
$package=Join-Path $root 'build/silksong/nexus/PharloomAtlas_1.1.0.zip'
if((Get-FileHash $package).Hash -ne 'FA52C4613FCA4C086EA0776065462C92C9CC121E8E0B2FD78D5A56C1DA2A7F1A'){throw 'Package hash mismatch'}
if(Get-Process '*silksong*' -ErrorAction SilentlyContinue){throw 'Save and exit Silksong first'}
& "$PSScriptRoot/Verify-Interfaces.ps1"
if($LASTEXITCODE){throw 'Interface verification failed'}
& "$PSScriptRoot/Verify-Patches.ps1"
if($LASTEXITCODE){throw 'Patch target verification failed'}
$plugins=Join-Path $GamePath 'BepInEx/plugins'
$config=Join-Path $GamePath 'BepInEx/config'
$target=Join-Path $plugins 'dakusan'
$backup=Join-Path $root ('build/silksong/nexus/atlas-backup/'+(Get-Date -Format 'yyyyMMddHHmmss'))
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$prior=@(Get-ChildItem $plugins -Recurse -File | ForEach-Object { [pscustomobject]@{Path=$_.FullName;Hash=(Get-FileHash $_.FullName).Hash} })
Copy-Item -LiteralPath $config -Destination "$backup/config" -Recurse
if(Test-Path $target){Copy-Item -LiteralPath $target -Destination "$backup/dakusan" -Recurse}
$save=Join-Path $env:USERPROFILE 'AppData/LocalLow/Team Cherry/Hollow Knight Silksong'
if(Test-Path $save){Copy-Item -LiteralPath $save -Destination "$backup/saves" -Recurse}
Copy-Item -LiteralPath $stage -Destination $plugins -Recurse -Force
$categories=Get-Content "$stage/Categories.json" -Raw | ConvertFrom-Json -AsHashtable
$all=@();$hidden=@()
foreach($group in $categories.Keys){
 foreach($id in $categories[$group].Keys){
  if($group -in @('Collectibles','Items','Equipment') -or $id -in @('103','105','107','168')){$all+=[int]$id}else{$hidden+=[int]$id}
 }
}
$states=ConvertTo-Json -InputObject @(@($all | Sort-Object),@(),@($hidden | Sort-Object)) -Compress -Depth 3
$atlas=@"
[Map Features]
Auto map = false
Unlock map = false
Show map in abyss = false

[Markers]
More markers = false
Force display Hornet pin (compass) = false
Highlight Hornet marker = None
Always show marker labels = false

[Map Controls]
Marker Zoom No Move-Reset = false

[Interface customization]
Language = zh
Sidebar width (also resizable w/ mouse) = 420

[Map Sidebar]
Starts open on game load = true
Show downloaded icon pictures = false
Show mouse with sidebar/search = true
Shortcut key: Show/hide the sidebar = F8

[Internal]
Write Atlas errors to error file = true
Check this to send Atlas errors to dev = false
Category States = $states
"@
Set-Content -LiteralPath "$config/com.dakusan.pharloomatlas.cfg" -Value $atlas -Encoding utf8
@'
[General]
Language = zh

[Quickness]
Skip intro = false
Auto load save slot = None

[Block Game Input]
Block all game input = false

[Force Show Mouse]
Enable = false
'@ | Set-Content -LiteralPath "$config/com.dakusan.silkdev.cfg" -Encoding utf8
foreach($file in Get-ChildItem $stage -Recurse -File){
 $relative=[IO.Path]::GetRelativePath($stage,$file.FullName)
 if((Get-FileHash $file.FullName).Hash -ne (Get-FileHash (Join-Path $target $relative)).Hash){throw "Install verification failed: $relative"}
}
foreach($file in $prior){
 if(!$file.Path.StartsWith($target,[StringComparison]::OrdinalIgnoreCase) -and (Get-FileHash $file.Path).Hash -ne $file.Hash){throw "Existing plugin changed: $($file.Path)"}
}
$items=Get-Content "$stage/Items.json" -Raw | ConvertFrom-Json -AsHashtable
$report=[ordered]@{Version='1.1.0';Source='https://silksong.dakusan.com/Downloads/PharloomAtlas_1.1.0.zip';PackageSHA256=(Get-FileHash $package).Hash;Backup=$backup;ExternalReferences=1446;NamedHarmonyTargets=32;NPCPins=@($items.Values | Where-Object {$_.C -eq 105}).Count;ShownCategories=$all.Count;OriginalPluginsVerified=$prior.Count;GameStarted=$false;RuntimeVerified=$false}
$report | ConvertTo-Json | Set-Content "$root/build/silksong/nexus/atlas-install.json" -Encoding utf8
$report | ConvertTo-Json
