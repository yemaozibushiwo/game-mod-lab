$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/../..").Path
$game='D:/SteamLibrary/steamapps/common/Hollow Knight Silksong'
if(Get-Process '*silksong*' -ErrorAction SilentlyContinue){throw 'Save and exit game before installing'}
& dotnet build "$PSScriptRoot/CompletionistMapZh.csproj" -c Release --nologo
if($LASTEXITCODE){throw 'Build failed; installation aborted'}
& "$PSScriptRoot/Verify.ps1"
$backup=Join-Path $root ('build/silksong/completionist-map-zh/backups/'+(Get-Date -Format 'yyyyMMddHHmmss'))
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$original=Join-Path $game 'BepInEx/plugins/CompletionistMap'
$target=Join-Path $game 'BepInEx/plugins/ModLabCompletionistMapZh'
$prior=@(Get-ChildItem "$game/BepInEx/plugins" -Recurse -File | Where-Object {!$_.FullName.StartsWith($target+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)} | ForEach-Object {[pscustomobject]@{Path=$_.FullName;Hash=(Get-FileHash $_.FullName).Hash}})
$prior | ConvertTo-Json | Set-Content "$backup/original-files.json" -Encoding utf8
Copy-Item -LiteralPath $original -Destination "$backup/CompletionistMap" -Recurse
Copy-Item -LiteralPath "$game/BepInEx/config/yorai.completionistmap.cfg" -Destination $backup
if(Test-Path $target){
 $resolved=(Resolve-Path $target).Path
 if($resolved -ne [IO.Path]::GetFullPath($target)){throw 'Unexpected translation path'}
 Move-Item -LiteralPath $resolved -Destination "$backup/previous-translation"
}
New-Item -ItemType Directory -Path $target | Out-Null
try{
 $source=Join-Path $root 'dist/silksong/completionist-map-zh/SilksongCompletionistMapZh.dll'
 Copy-Item -LiteralPath $source -Destination $target
 if((Get-FileHash $source).Hash -ne (Get-FileHash "$target/SilksongCompletionistMapZh.dll").Hash){throw 'Installed translation differs'}
 foreach($file in $prior){if((Get-FileHash $file.Path).Hash -ne $file.Hash){throw "Existing plugin changed: $($file.Path)"}}
 if((Get-FileHash "$backup/yorai.completionistmap.cfg").Hash -ne (Get-FileHash "$game/BepInEx/config/yorai.completionistmap.cfg").Hash){throw 'Settings changed'}
}catch{
 Move-Item -LiteralPath $target -Destination "$backup/failed-install"
 if(Test-Path "$backup/previous-translation"){Move-Item -LiteralPath "$backup/previous-translation" -Destination $target}
 throw
}
$report=[ordered]@{Version='0.1.1';OriginalVersion='1.0.3';Backup=$backup;Installed="$target/SilksongCompletionistMapZh.dll";SHA256=(Get-FileHash "$target/SilksongCompletionistMapZh.dll").Hash;Categories=36;NativeNameBindings=244;PreservedPluginFiles=$prior.Count;SettingsPreserved=$true;GameStarted=$false;RuntimeVerified=$false}
$report | ConvertTo-Json | Set-Content "$root/build/silksong/completionist-map-zh/install-report.json" -Encoding utf8
$report | ConvertTo-Json
