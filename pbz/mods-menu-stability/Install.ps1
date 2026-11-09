param([string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ')
$ErrorActionPreference = 'Stop'
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw '请先正常退出影之刃零。' }
$target = Join-Path $GameDir 'ProjectPBZ\Content\JavaScript\PBZModsMenu\Mods\PBZModsMenu\main.js'
$exe = Join-Path $GameDir 'platform\steam\PBZ.exe'
if ((Get-FileHash -LiteralPath $exe).Hash -ne '4415933CE33476F14C837ABB61A1B60AF8B78CD81783896501913A7AAC69E423') { throw '游戏版本不符，未修改。' }
if ((Get-FileHash -LiteralPath $target).Hash -ne '753544CF712F8790D9B9E409380499CCA0FEF5DE6895CEC88276126604605E9A') { throw 'Mods Menu 不是预期的 0.5.1 原文件，未修改。' }
$backup = Join-Path $PSScriptRoot ('..\..\backups\PBZ-menu-stability-' + (Get-Date -Format yyyyMMdd-HHmmss))
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$original = Join-Path $backup 'ModsMenu-0.5.1-original.js'
Copy-Item -LiteralPath $target -Destination $original
$save = Join-Path $GameDir 'ProjectPBZ\Saved\SaveGames'
if (Test-Path -LiteralPath $save) { Copy-Item -LiteralPath $save -Destination $backup -Recurse }
$patched = Join-Path $backup 'ModsMenu-0.5.1-patched.js'
& python (Join-Path $PSScriptRoot 'patch.py') $original $patched
if ($LASTEXITCODE -ne 0) { throw '生成补丁失败；游戏文件未修改。' }
& node --check $patched
if ($LASTEXITCODE -ne 0) { throw '补丁语法验证失败；游戏文件未修改。' }
if ((Get-FileHash -LiteralPath $patched).Hash -ne 'B39A2A9E291005EA87D29A60C977DC39212F4BB47920939FDB2A815B7A4CB384') { throw '补丁哈希不符。' }
if ((Get-FileHash -LiteralPath $target).Hash -ne '753544CF712F8790D9B9E409380499CCA0FEF5DE6895CEC88276126604605E9A') { throw '源文件被其他程序更改；未覆盖。' }
$stage = $target + '.modlab-tmp'
if (Test-Path -LiteralPath $stage) { throw '临时文件已存在，未覆盖。' }
Copy-Item -LiteralPath $patched -Destination $stage
[IO.File]::Move($stage, $target, $true)
Write-Output "Installed: $target"
Write-Output "Backup: $backup"
