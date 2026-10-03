param([Parameter(Mandatory=$true)][string]$Backup)
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Exit ELDEN RING normally before restoring.'}
$record=Get-Content -LiteralPath (Join-Path $Backup 'installation.json') -Raw | ConvertFrom-Json
$game=[IO.Path]::GetFullPath($record.gameDirectory)
$target=[IO.Path]::GetFullPath($record.installedPath)
$expected=Join-Path $game 'mod\action\script\c0000.hks'
if($target -ne $expected){throw 'Unexpected target in restoration record.'}
if(-not (Test-Path -LiteralPath $target)){Write-Output 'Player air-jump script already removed.'; exit}
if((Get-FileHash -LiteralPath $target).Hash -ne $record.installedSha256){throw 'Player script has changed; preserve it and merge manually.'}
if($record.hadOriginal){
 $original=Join-Path $Backup 'c0000.hks.original'
 Copy-Item -LiteralPath $original -Destination $target -Force
 if((Get-FileHash -LiteralPath $original).Hash -ne (Get-FileHash -LiteralPath $target).Hash){throw 'Restoration verification failed.'}
}else{Remove-Item -LiteralPath $target}
Write-Output 'Player air-jump script restored. Saves and other mods were not changed.'
