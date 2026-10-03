param(
    [string]$Python = 'python',
    [string]$CMake = 'C:\Program Files\Microsoft Visual Studio\18\Community\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$source=Join-Path $root 'build\quest-next\patched'
$native=Join-Path $root 'build\quest-next\native'
& $Python (Join-Path $PSScriptRoot 'generate.py') --output $source
if($LASTEXITCODE) { throw 'Guidance generation failed.' }
& $CMake -S $source -B $native -A x64
if($LASTEXITCODE) { throw 'CMake configuration failed.' }
& $CMake --build $native --config Release --parallel 4
if($LASTEXITCODE) { throw 'Native build failed.' }
$out=Join-Path $root 'dist\elden-ring\quest-next'
New-Item -ItemType Directory -Force -Path $out | Out-Null
Copy-Item -LiteralPath (Join-Path $native 'Release\erquestlog.dll') -Destination $out -Force
Copy-Item -LiteralPath (Join-Path $source 'questlog_next.lang') -Destination $out -Force
Copy-Item -LiteralPath (Join-Path $source 'manifest.json') -Destination $out -Force
$license=@((Get-Content -LiteralPath (Join-Path $source 'LICENSE.txt') -Raw), (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'data\QUESTPATH-LICENSE.txt') -Raw)) -join "`r`n`r`n"
Set-Content -LiteralPath (Join-Path $out 'QuestNext-LICENSE.txt') -Value $license.TrimEnd() -Encoding utf8
Write-Output "Built: $out"
