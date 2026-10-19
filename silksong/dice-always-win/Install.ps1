param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
& "$PSScriptRoot/Verify.ps1" -GamePath $GamePath
$source=(Resolve-Path "$PSScriptRoot/../../dist/silksong/dice-always-win/SilksongDiceAlwaysWin.dll").Path
$target=Join-Path $GamePath 'BepInEx/plugins/ModLabDiceAlwaysWin/SilksongDiceAlwaysWin.dll'
if(Test-Path -LiteralPath $target){
 if(Get-Process -Name '*Silksong*' -ErrorAction SilentlyContinue){throw '请保存并正常退出游戏后更新已有插件。'}
 Copy-Item -LiteralPath $target -Destination "$target.$(Get-Date -Format yyyyMMddHHmmss).bak"
}
New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
Copy-Item -LiteralPath $source -Destination $target -Force
if((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $target).Hash){throw 'Installed DLL hash mismatch'}
Write-Host 'Dice Always Win installed for next game startup. Game not launched.'
