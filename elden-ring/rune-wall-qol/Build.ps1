param(
    [string]$GameDir = 'D:\SteamLibrary\steamapps\common\ELDEN RING\Game',
    [string]$Nuxe = 'D:\Code\EldenRingStory\tools\Nuxe-cli\Nuxe.exe',
    [string]$GoodsParamdef = 'D:\Code\EldenRingStory\tools\WitchyBND-3.0.1.0\Assets\Paramdex\ER\Defs\EquipParamGoods.xml',
    [Parameter(Mandatory=$true)][string]$Output
)
$ErrorActionPreference='Stop'
$game=(Resolve-Path -LiteralPath $GameDir).Path
$nuxePath=(Resolve-Path -LiteralPath $Nuxe).Path
$outputPath=[IO.Path]::GetFullPath($Output)
if(Test-Path -LiteralPath $outputPath) { throw 'Use a new output directory to avoid stale build files.' }
$work=Join-Path ([IO.Path]::GetTempPath()) ('RuneWallQol-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
function Extract([string]$Filter) {
    $arguments='--cli-unpack "{0}" "{1}" "{2}"' -f $game,$work,$Filter
    $process=Start-Process -FilePath $nuxePath -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru
    if($process.ExitCode -ne 0) { throw "Game extraction failed: $($process.ExitCode)" }
}
Extract '(event/.*emevd|map/mapstudio/.*msb)'
$mod=Join-Path $game 'mod'
if(Test-Path -LiteralPath (Join-Path $mod 'event')) {
    foreach($file in Get-ChildItem -LiteralPath (Join-Path $mod 'event') -Filter '*.emevd.dcx' -File) {
        Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $work ('event\'+$file.Name)) -Force
    }
}
$project=Join-Path $PSScriptRoot 'RuneWallQol.csproj'
dotnet build $project -c Release
if($LASTEXITCODE -ne 0) { throw 'Build failed.' }
$programDir=Join-Path $PSScriptRoot 'bin\Release\net10.0'
Copy-Item -LiteralPath (Join-Path $game 'oo2core_6_win64.dll') -Destination $programDir -Force
$program=Join-Path $programDir 'RuneWallQol.exe'
$scan=@(& $program scan $work)
if($LASTEXITCODE -ne 0) { throw 'Wall scan failed.' }
$models=@($scan | Where-Object { $_ -match '^aeg\d{3}_\d{3}$' })
if($models.Count -eq 0) { throw 'No wall models found.' }
Extract ('asset/aeg/.*/('+($models -join '|')+')\.geombnd\.dcx$')
foreach($model in $models) {
    $relative='asset\aeg\'+$model.Substring(0,6)+'\'+$model+'.geombnd.dcx'
    $override=Join-Path $mod $relative
    if(Test-Path -LiteralPath $override) { Copy-Item -LiteralPath $override -Destination (Join-Path $work $relative) -Force }
}
$regulation=Join-Path $mod 'regulation.bin'
if(-not(Test-Path -LiteralPath $regulation)) { $regulation=Join-Path $game 'regulation.bin' }
& $program build $work $regulation $GoodsParamdef $outputPath
if($LASTEXITCODE -ne 0) { throw 'Patch or verification failed; output is not ready to install.' }
Write-Output "Build source: $work"
Write-Output "Verified output: $outputPath"
