param([Parameter(Mandatory)][string]$BackupDirectory)
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Exit ELDEN RING normally before restoring.'}
$backup=[IO.Path]::GetFullPath($BackupDirectory)
$state=Get-Content -LiteralPath (Join-Path $backup 'installation.json') -Raw | ConvertFrom-Json
$destination=Join-Path ([IO.Path]::GetFullPath($state.gameDirectory)) 'mods\WeaponBuildSort.dll'
if([IO.Path]::GetFullPath($state.installedPath) -ne [IO.Path]::GetFullPath($destination)){throw 'Unexpected DLL target.'}
if(Test-Path -LiteralPath $destination){
 if((Get-FileHash -LiteralPath $destination).Hash -ne $state.installedSha256){throw 'DLL changed since installation.'}
 if($state.hadOriginal){Copy-Item -LiteralPath (Join-Path $backup 'WeaponBuildSort.dll.original') -Destination $destination -Force}
 else{Remove-Item -LiteralPath $destination}
}
Write-Output 'WeaponBuildSort restored/removed; character progress unchanged.'
