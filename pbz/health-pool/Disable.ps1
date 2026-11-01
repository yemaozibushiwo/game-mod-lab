param([string]$GameDir = 'D:\SteamLibrary\steamapps\common\PBZ')
$ErrorActionPreference = 'Stop'
if (Get-Process PBZ -ErrorAction SilentlyContinue) { throw 'Close PBZ before disabling.' }
$marker = Join-Path $GameDir 'platform\steam\ue4ss\Mods\PBZHealthPool\enabled.txt'
if (Test-Path -LiteralPath $marker) { Rename-Item -LiteralPath $marker -NewName ('disabled-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.txt') }
Write-Output 'Disabled. Start the game and rest at a bell to refill the gourd.'
