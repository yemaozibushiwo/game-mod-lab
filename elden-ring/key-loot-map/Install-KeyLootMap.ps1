param(
    [Parameter(Mandatory = $true)]
    [string]$GameDir,
    [string]$MapStudioDir = 'D:\Code\EldenRingStory\extraction\raw\DLC\map\mapstudio'
)

$ErrorActionPreference = 'Stop'
throw 'Legacy DLL map installer is retired. Use Build-CompatibleRegulation.ps1 and Install-NativeMapForGoblins.ps1.'
$expectedHash = '69E6D0CC63DCF1E5FEE0F425517334C3B63B39872894FFBF8E30DFB4E2961A2D'
$game = (Resolve-Path -LiteralPath $GameDir).Path
$mapDir = (Resolve-Path -LiteralPath $MapStudioDir).Path
$launcher = Join-Path $game 'launchmod_eldenring.bat'
if (-not (Test-Path -LiteralPath $launcher)) {
    throw "Mod launch script is missing: $launcher"
}
if (Get-Process -Name 'eldenring' -ErrorAction SilentlyContinue) {
    throw 'Exit ELDEN RING normally before installing the map DLL.'
}
if (@(Get-ChildItem -LiteralPath $mapDir -Filter '*_00.msb.dcx' -File).Count -lt 500) {
    throw "MapStudio directory is incomplete (expected 500+ _00 MSB files): $mapDir"
}

$dllSource = Join-Path $PSScriptRoot '..\..\dist\elden-ring\MapForGoblins.dll'
if ((Get-FileHash -LiteralPath $dllSource -Algorithm SHA256).Hash -ne $expectedHash) {
    throw "Patched DLL hash does not match the verified build: $dllSource"
}
$iniSource = Join-Path $PSScriptRoot 'MapForGoblins.ini'
$ini = Get-Content -LiteralPath $iniSource -Raw
$ini = $ini -replace '(?m)^loot_msb_dir\s*=.*$', ('loot_msb_dir = ' + $mapDir)

$mods = Join-Path $game 'mods'
New-Item -ItemType Directory -Path $mods -Force | Out-Null
$dllTarget = Join-Path $mods 'MapForGoblins.dll'
$iniTarget = Join-Path $mods 'MapForGoblins.ini'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
foreach ($target in @($dllTarget, $iniTarget)) {
    if (Test-Path -LiteralPath $target) {
        Copy-Item -LiteralPath $target -Destination ($target + '.before-key-loot-map.' + $stamp + '.bak')
    }
}
Copy-Item -LiteralPath $dllSource -Destination $dllTarget -Force
[System.IO.File]::WriteAllText($iniTarget, $ini, [System.Text.UTF8Encoding]::new($false))
if ((Get-FileHash -LiteralPath $dllTarget -Algorithm SHA256).Hash -ne $expectedHash) {
    throw 'Installed DLL hash differs from the verified build.'
}
Write-Output "DLL: $dllTarget"
Write-Output "Config: $iniTarget"
Write-Output "MapStudio: $mapDir"
Write-Output "Start via: $launcher"
