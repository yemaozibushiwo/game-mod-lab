param(
    [string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong',
    [string]$LoaderPath = "$PSScriptRoot\..\..\build\silksong\loader"
)
$ErrorActionPreference = 'Stop'
$GamePath = (Resolve-Path -LiteralPath $GamePath).Path
if (!(Test-Path -LiteralPath (Join-Path $GamePath 'Hollow Knight Silksong.exe'))) {
    throw 'Not a Silksong game directory.'
}
$plugin = "$PSScriptRoot\..\..\dist\silksong\auto-loot\SilksongAutoLoot.dll"
if (!(Test-Path -LiteralPath $plugin)) { throw 'Build SilksongAutoLoot.dll first.' }
& "$PSScriptRoot\Verify.ps1" -GamePath $GamePath -LoaderPath $LoaderPath
$core = Join-Path $GamePath 'BepInEx\core\BepInEx.dll'
if (!(Test-Path -LiteralPath $core)) {
    if (Test-Path -LiteralPath (Join-Path $GamePath 'winhttp.dll')) {
        throw 'An existing winhttp.dll is present; refusing to replace an unknown loader.'
    }
    foreach ($file in @('winhttp.dll', 'doorstop_config.ini', '.doorstop_version')) {
        if (Test-Path -LiteralPath (Join-Path $GamePath $file)) {
            throw "Existing $file would be overwritten."
        }
        if (!(Test-Path -LiteralPath (Join-Path $LoaderPath $file))) { throw "Loader missing $file." }
    }
    if (Test-Path -LiteralPath (Join-Path $GamePath 'BepInEx')) {
        throw 'An incomplete BepInEx installation exists; inspect it first.'
    }
    Copy-Item -LiteralPath "$LoaderPath\BepInEx" -Destination $GamePath -Recurse
    foreach ($file in @('winhttp.dll', 'doorstop_config.ini', '.doorstop_version')) {
        Copy-Item -LiteralPath (Join-Path $LoaderPath $file) -Destination $GamePath
    }
}
$pluginDir = Join-Path $GamePath 'BepInEx\plugins\ModLabAutoLoot'
$configDir = Join-Path $GamePath 'BepInEx\config'
New-Item -ItemType Directory -Path $pluginDir, $configDir -Force | Out-Null
$destination = Join-Path $pluginDir 'SilksongAutoLoot.dll'
if (Test-Path -LiteralPath $destination) {
    if (Get-Process -Name 'Hollow Knight Silksong' -ErrorAction SilentlyContinue) {
        throw 'Exit the game before replacing an existing Auto Loot plugin.'
    }
    Copy-Item -LiteralPath $destination -Destination "$destination.$(Get-Date -Format yyyyMMddHHmmss).bak"
}
Copy-Item -LiteralPath $plugin -Destination $destination -Force
$config = Join-Path $configDir 'modlab.silksong.autoloot.cfg'
if (!(Test-Path -LiteralPath $config)) {
    Copy-Item -LiteralPath "$PSScriptRoot\modlab.silksong.autoloot.cfg.example" -Destination $config
}
if ((Get-FileHash $plugin).Hash -ne (Get-FileHash $destination).Hash) {
    throw 'Installed plugin checksum does not match build.'
}
Write-Host "Installed: $destination"
Write-Host "Config: $config"
Write-Host 'Restart Silksong normally to load the plugin. Runtime verification is still required.'
