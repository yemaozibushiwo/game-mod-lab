param(
    [string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong',
    [string]$PackageCache = "$PSScriptRoot\..\..\build\silksong\benchwarp-packages",
    [switch]$StageForRestart
)
$ErrorActionPreference = 'Stop'
$GamePath = (Resolve-Path -LiteralPath $GamePath).Path
if (!(Test-Path -LiteralPath (Join-Path $GamePath 'Hollow Knight Silksong.exe'))) { throw 'Not a Silksong game directory.' }
if ((Get-Process -Name 'Hollow Knight Silksong' -ErrorAction SilentlyContinue) -and !$StageForRestart) { throw 'Exit the game, or use -StageForRestart to install for next launch.' }
New-Item -ItemType Directory -Path $PackageCache -Force | Out-Null
$PackageCache = (Resolve-Path -LiteralPath $PackageCache).Path
$packages = Get-Content -LiteralPath "$PSScriptRoot\packages.lock.json" -Raw | ConvertFrom-Json
# Finish downloads and check every source before changing the game directory.
foreach ($package in $packages) {
    $archive = Join-Path $PackageCache "$($package.folder).zip"
    if (!(Test-Path -LiteralPath $archive)) { Invoke-WebRequest -Uri $package.url -OutFile $archive }
    if ((Get-FileHash -LiteralPath $archive).Hash -ne $package.sha256) { throw "Package checksum mismatch: $($package.id)" }
    $folder = Join-Path $PackageCache $package.folder
    if (!(Test-Path -LiteralPath $folder)) { Expand-Archive -LiteralPath $archive -DestinationPath $folder }
    foreach ($file in $package.files) {
        $source = Join-Path $folder $file.source
        if ((Get-FileHash -LiteralPath $source).Hash -ne $file.sha256) { throw "Payload checksum mismatch: $source" }
    }
}
$timestamp = Get-Date -Format 'yyyyMMddHHmmssfff'
$backupRoot = Join-Path $GamePath "BepInEx\modlab-backups\benchwarp-$timestamp"
New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
$savePath = Join-Path $env:USERPROFILE 'AppData\LocalLow\Team Cherry\Hollow Knight Silksong'
if (Test-Path -LiteralPath $savePath) {
    $saveBackup = "$PSScriptRoot\..\..\build\silksong\save-backups\$timestamp"
    New-Item -ItemType Directory -Path $saveBackup -Force | Out-Null
    foreach ($save in Get-ChildItem -LiteralPath $savePath -Recurse -File -Filter '*.dat*') {
        $relative = [IO.Path]::GetRelativePath($savePath,$save.FullName)
        $target = Join-Path $saveBackup $relative
        New-Item -ItemType Directory -Path (Split-Path $target -Parent) -Force | Out-Null
        Copy-Item -LiteralPath $save.FullName -Destination $target
    }
    Write-Host "Save backup: $saveBackup"
}
$changes = [Collections.Generic.List[object]]::new()
function Install-File([string]$source,[string]$relative) {
    $destination = [IO.Path]::GetFullPath((Join-Path $GamePath $relative))
    if (!$destination.StartsWith($GamePath + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid package target.' }
    if ((Test-Path -LiteralPath $destination) -and ((Get-FileHash -LiteralPath $source).Hash -eq (Get-FileHash -LiteralPath $destination).Hash)) { return }
    New-Item -ItemType Directory -Path (Split-Path $destination -Parent) -Force | Out-Null
    $backup = $null
    if (Test-Path -LiteralPath $destination) {
        $backup = "$destination.$timestamp.bak"
        New-Item -ItemType Directory -Path (Split-Path $backup -Parent) -Force | Out-Null
        try { Move-Item -LiteralPath $destination -Destination $backup } catch { throw "Cannot replace mapped file $relative. Exit the game normally and rerun this installer. $($_.Exception.Message)" }
    }
    $changes.Add([pscustomobject]@{Target=$destination;Backup=$backup})
    Copy-Item -LiteralPath $source -Destination $destination
    if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $destination).Hash) { throw "Installed checksum mismatch: $relative" }
}
try {
    # Retire older copies of each upgraded plugin package; BepInEx must see only one version.
    $dependencyRoot = Join-Path $GamePath 'BepInEx/plugins/BenchwarpDependencies'
    if (Test-Path -LiteralPath $dependencyRoot) {
        foreach ($package in $packages) {
            $family = $package.folder -replace '-[0-9]+\.[0-9]+\.[0-9]+$', ''
            foreach ($old in Get-ChildItem -LiteralPath $dependencyRoot -Directory) {
                $oldFamily = $old.Name -replace '-[0-9]+\.[0-9]+\.[0-9]+$', ''
                if ($old.Name -eq $package.folder -or $oldFamily -ne $family) { continue }
                foreach ($dll in Get-ChildItem -LiteralPath $old.FullName -Recurse -Filter '*.dll' -File) {
                    $backup = "$($dll.FullName).$timestamp.bak"
                    Move-Item -LiteralPath $dll.FullName -Destination $backup
                    $changes.Add([pscustomobject]@{Target=$dll.FullName;Backup=$backup})
                }
            }
        }
    }
    foreach ($package in $packages) {
        foreach ($file in $package.files) { Install-File (Join-Path (Join-Path $PackageCache $package.folder) $file.source) $file.target }
    }
    Install-File "$PSScriptRoot\io.github.homothetyhk.benchwarp.cfg.example" 'BepInEx\config\io.github.homothetyhk.benchwarp.cfg'
    $loaderConfig = Join-Path $GamePath 'BepInEx\config\BepInEx.cfg'
    if (Test-Path -LiteralPath $loaderConfig) {
        $text = Get-Content -LiteralPath $loaderConfig -Raw
        $text = $text -replace '(?m)^HideManagerGameObject\s*=.*$', 'HideManagerGameObject = true'
        $stagedConfig = Join-Path $PackageCache 'BepInEx.cfg.staged'
        [IO.File]::WriteAllText($stagedConfig,$text)
        Install-File $stagedConfig 'BepInEx\config\BepInEx.cfg'
    }
    $changes | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $backupRoot 'changes.json')
    $packages | Select-Object id,sha256 | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $backupRoot 'packages.json')
} catch {
    for ($i=$changes.Count-1; $i -ge 0; $i--) {
        $change = $changes[$i]
        if (Test-Path -LiteralPath $change.Target) { Remove-Item -LiteralPath $change.Target }
        if ($change.Backup) { Move-Item -LiteralPath $change.Backup -Destination $change.Target }
    }
    throw
}
Write-Host "Installed Benchwarp 1.2.0 and dependencies. Backup: $backupRoot"
Write-Host 'Restart normally. Pause, select a visited bench, then click Warp. Runtime verification remains required.'
