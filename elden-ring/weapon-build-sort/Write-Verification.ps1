$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$output=Join-Path $repo 'dist\elden-ring\weapon-build-sort'
New-Item -ItemType Directory -Path $output -Force | Out-Null
@{
 version='0.1.0'
 outputSha256=(Get-FileHash -LiteralPath (Join-Path $repo 'dist\elden-ring\WeaponBuildSort.dll')).Hash
 supportedBuilds=@(@{gameVersion='1.17.1';peTimestamp='6A96B418';sizeOfImage='05E0DA00'},@{gameVersion='2.7.2.0';peTimestamp='6AABF7E7';sizeOfImage='05DFD600'})
 checks=@{coreAndSession=1297;compiled=$true;nativeMenuVerified=$false;nativeSortingVerified=$false}
 generatedAt=(Get-Date -Format o)
} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $output 'verification.json') -Encoding utf8
