$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$exe=Join-Path $root 'dist\mod-manager\ModManager.exe'
if(-not(Test-Path -LiteralPath $exe)){& (Join-Path $PSScriptRoot 'Build.ps1')}
$shell=New-Object -ComObject WScript.Shell
$shortcut=$shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Game Mod Lab - 预览与配置.lnk'))
$shortcut.TargetPath=$exe
$shortcut.WorkingDirectory=Split-Path $exe -Parent
$shortcut.Description='查看只狼与艾尔登法环模组，在游戏关闭时配置开关'
$shortcut.Save()
Write-Output 'Created desktop entrance: Game Mod Lab - 预览与配置'
