param(
    [string]$CurrentRegulation = 'D:\SteamLibrary\steamapps\common\ELDEN RING\Game\regulation.bin',
    [Parameter(Mandatory = $true)][string]$OfficialRegulation,
    [Parameter(Mandatory = $true)][string]$Output,
    [ValidateSet('Full', 'KeyItems')][string]$Profile = 'Full',
    [string]$WitchyBnd = 'D:\Code\EldenRingStory\tools\WitchyBND-3.0.1.0\WitchyBND.exe'
)

$ErrorActionPreference = 'Stop'
foreach ($path in @($CurrentRegulation, $OfficialRegulation, $WitchyBnd)) {
    if (-not (Test-Path -LiteralPath $path)) { throw "Missing prerequisite: $path" }
}
$work = Join-Path ([System.IO.Path]::GetTempPath()) ('MapForGoblins-build-' + [guid]::NewGuid().ToString('N'))
$currentDir = Join-Path $work 'current'
$officialDir = Join-Path $work 'official'
New-Item -ItemType Directory -Path $currentDir, $officialDir | Out-Null
Copy-Item -LiteralPath $CurrentRegulation -Destination (Join-Path $currentDir 'regulation.bin')
Copy-Item -LiteralPath $OfficialRegulation -Destination (Join-Path $officialDir 'regulation.bin')

function InvokeWitchy([string]$InputFile) {
    $ErrorActionPreference = 'Continue'
    & $WitchyBnd -p $InputFile 2>$null | Out-Null
}
foreach ($dir in @($currentDir, $officialDir)) {
    InvokeWitchy (Join-Path $dir 'regulation.bin')
    $folder = Join-Path $dir 'regulation-bin'
    $param = Join-Path $folder 'WorldMapPointParam.param'
    if (-not (Test-Path -LiteralPath $param)) { throw "Could not unpack regulation: $dir" }
    InvokeWitchy $param
    if (-not (Test-Path -LiteralPath ($param + '.xml'))) { throw "Could not unpack map param: $dir" }
}

$currentXml = Join-Path $currentDir 'regulation-bin\WorldMapPointParam.param.xml'
$officialXml = Join-Path $officialDir 'regulation-bin\WorldMapPointParam.param.xml'
[xml]$current = [System.IO.File]::ReadAllText($currentXml)
[xml]$official = [System.IO.File]::ReadAllText($officialXml)
if ($current.param.paramdef.OuterXml -ne $official.param.paramdef.OuterXml) {
    throw 'WorldMapPointParam schema differs; update the merge procedure before proceeding.'
}
$ids = @{}
foreach ($row in $current.param.rows.row) { $ids[$row.id] = $true }
$newRows = [System.Text.StringBuilder]::new()
$count = 0
function IncludeMarker([System.Xml.XmlElement]$Row) {
    if ($Profile -eq 'Full') { return $true }
    $flag = [int]$Row.GetAttribute('textEnableFlagId1')
    # The source ESD maps these flags to the categories in the grace menu.
    # Preserve progression, unique equipment, talismans, and upgrade materials.
    return (($flag -ge 10007010 -and $flag -le 10007049) -or
            ($flag -ge 10007062 -and $flag -le 10007063) -or
            ($flag -ge 10007067 -and $flag -le 10007084) -or
            ($flag -ge 10007131 -and $flag -le 10007168) -or
            ($flag -ge 10007177 -and $flag -le 10007179) -or
            ($flag -ge 10007181 -and $flag -le 10007202) -or
            $flag -eq 10007206 -or
            $flag -in @(10007001, 10007002, 10007003, 10007007, 10007009))
}
foreach ($row in $official.param.rows.row) {
    if ($ids.ContainsKey($row.id)) { continue }
    if (-not (IncludeMarker $row)) { continue }
    [void]$newRows.AppendLine($row.OuterXml)
    $count++
}
if ($count -le 0) { throw 'No new map marker rows found.' }
$text = [System.IO.File]::ReadAllText($currentXml)
$text = $text.Replace('</rows>', $newRows.ToString() + '</rows>')
[System.IO.File]::WriteAllText($currentXml, $text, [System.Text.UTF8Encoding]::new($false))
InvokeWitchy $currentXml
$mergedParam = Join-Path $currentDir 'regulation-bin\WorldMapPointParam.param'
if (-not (Test-Path -LiteralPath $mergedParam)) { throw 'Could not repack map param.' }

$project = Join-Path $PSScriptRoot 'MergeNativeMap.csproj'
dotnet run --project $project -c Release -- $CurrentRegulation $mergedParam $Output
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $Output)) { throw 'Could not build merged regulation.' }
Write-Output "Added marker rows: $count"
Write-Output "Profile: $Profile"
Write-Output "Output: $Output"
