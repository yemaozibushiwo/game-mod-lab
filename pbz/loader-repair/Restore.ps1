param([string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ')
$ErrorActionPreference='Stop'
if(Get-Process PBZ -ErrorAction SilentlyContinue){throw '请先正常退出影之刃零。'}
$old=Join-Path $PSScriptRoot '..\..\backups\PBZ-loader-crash-20261107-212751\UE4SS.dll'
if((Get-FileHash -LiteralPath $old).Hash -ne 'E1FB9A7E1D868AFEF6A091C2012E711C3EC47F05D100BA37F9631A4F75F31DF2'){throw '旧版备份哈希不符。'}
$target=Join-Path $GameDir 'platform\steam\ue4ss\UE4SS.dll'
if((Get-FileHash -LiteralPath $target).Hash -ne 'AAB30033E336DF1FEAE7EE5F175A7DBDBDC0630C9C3D70F3086D212F25009F8B'){throw '当前加载器已改变，停止覆盖。'}
$proxy=Join-Path $GameDir 'platform\steam\dwmapi.dll'
if((Get-FileHash -LiteralPath $proxy).Hash -ne '99F8BD82F5A4B730525CF4784ECDDE6BC80017D62FBA2B124EC44BF8932B247C'){throw '当前代理已改变，停止覆盖。'}
$oldProxy=Join-Path $PSScriptRoot '..\..\backups\PBZ-loader-crash-20261107-212751\dwmapi.dll'
if((Get-FileHash -LiteralPath $oldProxy).Hash -ne 'BEA75C36C6824A36A36E640B4F246B5EAFF108A968E4648ED4500F5EF25D6946'){throw '旧代理备份哈希不符。'}
Copy-Item -LiteralPath $old -Destination $target -Force
Copy-Item -LiteralPath $oldProxy -Destination $proxy -Force
$settings=Join-Path $GameDir 'platform\steam\ue4ss\UE4SS-settings.ini'
$text=Get-Content -LiteralPath $settings -Raw
$text=[regex]::Replace($text,'(?m)^SigScannerNumThreads\s*=\s*1\s*$','SigScannerNumThreads = 8')
[IO.File]::WriteAllText($settings,$text)
Write-Output '已恢复 UE4SS 1195 和原始立即加载代理；存档和模组保持不变。'
