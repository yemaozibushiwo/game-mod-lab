$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
& "$PSScriptRoot\build.cmd"
if($LASTEXITCODE -ne 0){throw 'InfiniteLarvalTears compilation or tests failed.'}
$out=Join-Path $repo 'dist\elden-ring'
$dll=Join-Path $out 'InfiniteLarvalTears.dll'
$package=Join-Path $repo 'build\infinite-larval-tears\package'
New-Item -ItemType Directory -Path $package -Force | Out-Null
$files=@(
    @{From=$dll;Name='InfiniteLarvalTears.dll'},
    @{From=(Join-Path $PSScriptRoot '使用说明.txt');Name='使用说明.txt'},
    @{From=(Join-Path $PSScriptRoot 'InfiniteLarvalTears.ini.example');Name='InfiniteLarvalTears.ini.example'},
    @{From=(Join-Path $repo 'third_party\MinHook\LICENSE.txt');Name='LICENSE-MinHook.txt'}
)
$archiveFiles=@()
foreach($file in $files){
    $destination=Join-Path $package $file.Name
    Copy-Item -LiteralPath $file.From -Destination $destination -Force
    if((Get-FileHash -LiteralPath $destination).Hash -ne (Get-FileHash -LiteralPath $file.From).Hash){throw 'Package copy verification failed.'}
    $archiveFiles+=$destination
}
$archive=Join-Path $out 'InfiniteLarvalTears-0.1.0.zip'
Compress-Archive -LiteralPath $archiveFiles -DestinationPath $archive -Force
$reportDirectory=Join-Path $out 'infinite-larval-tears'
New-Item -ItemType Directory -Path $reportDirectory -Force | Out-Null
@{version='0.1.0';supportedBuilds=@(@{gameVersion='1.17.1';peTimestamp='6A96B418';sizeOfImage='05E0DA00';hookRva='0208AD90'},@{gameVersion='2.7.2.0';peTimestamp='6AABF7E7';sizeOfImage='05DFD600';hookRva='0208C4C0'});goods=@(8185,2008033);outputSha256=(Get-FileHash -LiteralPath $dll).Hash;archiveSha256=(Get-FileHash -LiteralPath $archive).Hash;coreTestsPassed=$true;nativeDetourTestsPassed=$true;gameplayVerified=$false} |
    ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $reportDirectory 'verification.json') -Encoding UTF8
Write-Output "Share package: $archive"
