param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
& "$PSScriptRoot/Verify.ps1" -GamePath $GamePath
$source=(Resolve-Path "$PSScriptRoot/../../dist/silksong/shop-discount/SilksongShopDiscount.dll").Path
$target=Join-Path $GamePath 'BepInEx/plugins/ModLabShopDiscount/SilksongShopDiscount.dll'
$config=Join-Path $GamePath 'BepInEx/config/modlab.silksong.shopdiscount.cfg'
New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
if(Test-Path -LiteralPath $target){
 if(Get-Process -Name '*Silksong*' -ErrorAction SilentlyContinue){throw '请正常退出游戏后更新已有插件。'}
 Copy-Item -LiteralPath $target -Destination "$target.$(Get-Date -Format yyyyMMddHHmmss).bak"
}
Copy-Item -LiteralPath $source -Destination $target -Force
if(!(Test-Path -LiteralPath $config)){"[General]`r`nEnabled = true`r`n" | Set-Content -LiteralPath $config -Encoding UTF8}
if((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $target).Hash){throw 'DLL hash mismatch'}
Write-Host 'Shop Discount installed for next game startup.'
