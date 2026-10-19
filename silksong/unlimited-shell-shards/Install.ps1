param(
    [string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong',
    [string]$LoaderPath = "$PSScriptRoot\..\..\build\silksong\loader",
    [switch]$StageForRestart
)
$ErrorActionPreference = 'Stop'
$GamePath = (Resolve-Path -LiteralPath $GamePath).Path
if (!(Test-Path -LiteralPath (Join-Path $GamePath 'Hollow Knight Silksong.exe'))) {
    throw 'Not a Silksong game directory.'
}
if (!(Test-Path -LiteralPath (Join-Path $GamePath 'BepInEx\core\BepInEx.dll'))) {
    throw 'Install BepInEx first (the Auto Loot installer can set it up).'
}
$plugin = "$PSScriptRoot\..\..\dist\silksong\unlimited-shell-shards\SilksongUnlimitedShellShards.dll"
if (!(Test-Path -LiteralPath $plugin)) { throw 'Build SilksongUnlimitedShellShards.dll first.' }
& "$PSScriptRoot\Verify.ps1" -GamePath $GamePath -LoaderPath $LoaderPath
$pluginDir = Join-Path $GamePath 'BepInEx\plugins\ModLabUnlimitedShellShards'
$configDir = Join-Path $GamePath 'BepInEx\config'
New-Item -ItemType Directory -Path $pluginDir, $configDir -Force | Out-Null
$destination = Join-Path $pluginDir 'SilksongUnlimitedShellShards.dll'
$backup = $null
if (Test-Path -LiteralPath $destination) {
    if ((Get-Process -Name 'Hollow Knight Silksong' -ErrorAction SilentlyContinue) -and !$StageForRestart) {
        throw 'Exit the game before replacing an existing Unlimited Shell Shards plugin.'
    }
    # A running Mono process maps the DLL and prevents overwriting its bytes.
    # Rename the old file intact, then install the replacement for next startup.
    $backup = "$destination.$(Get-Date -Format yyyyMMddHHmmssfff).bak"
    Move-Item -LiteralPath $destination -Destination $backup
}
try {
    Copy-Item -LiteralPath $plugin -Destination $destination
} catch {
    if ($backup -and !(Test-Path -LiteralPath $destination)) {
        Move-Item -LiteralPath $backup -Destination $destination
    }
    throw
}
$config = Join-Path $configDir 'modlab.silksong.unlimitedshellshards.cfg'
if (!(Test-Path -LiteralPath $config)) {
    Copy-Item -LiteralPath "$PSScriptRoot\modlab.silksong.unlimitedshellshards.cfg.example" -Destination $config
}
if ((Get-FileHash $plugin).Hash -ne (Get-FileHash $destination).Hash) {
    throw 'Installed plugin checksum does not match build.'
}
Write-Host "Installed: $destination"
Write-Host "Config: $config"
Write-Host 'Restart Silksong normally to load the plugin. Runtime verification is still required.'
