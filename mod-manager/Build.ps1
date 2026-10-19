$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$out=Join-Path $root 'dist\mod-manager'
New-Item -ItemType Directory -Path $out -Force | Out-Null
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:winexe /platform:x64 /optimize+ /utf8output /reference:System.Windows.Forms.dll /reference:System.Drawing.dll /reference:System.Web.Extensions.dll /out:"$out\ModManager.exe" "$PSScriptRoot\Program.cs"
if($LASTEXITCODE -ne 0){throw 'ModManager build failed.'}
Write-Output "Built $out\ModManager.exe (.NET Framework 4.x; no extra runtime installation)."
