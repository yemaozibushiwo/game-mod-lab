param([Parameter(Mandatory)][string]$BackupDirectory)
$ErrorActionPreference='Stop'
if(Get-Process -Name eldenring -ErrorAction SilentlyContinue){throw 'Exit ELDEN RING normally before restoring the DLL.'}
$backup=[IO.Path]::GetFullPath($BackupDirectory)
$state=Get-Content -LiteralPath (Join-Path $backup 'installation.json') -Raw | ConvertFrom-Json
$expected=Join-Path ([IO.Path]::GetFullPath($state.gameDirectory)) 'mods\AutoSmithStones.dll'
if([IO.Path]::GetFullPath($state.installedPath) -ne [IO.Path]::GetFullPath($expected)){throw 'Unexpected DLL target.'}
if(Test-Path -LiteralPath $expected){
 if((Get-FileHash -LiteralPath $expected).Hash -ne $state.installedSha256){throw 'DLL has changed since installation.'}
 if($state.hadOriginal){Copy-Item -LiteralPath (Join-Path $backup 'AutoSmithStones.dll.original') -Destination $expected -Force}
 else{Remove-Item -LiteralPath $expected}
}
Write-Output 'AutoSmithStones restored/removed. Saved character progress was not reverted.'
