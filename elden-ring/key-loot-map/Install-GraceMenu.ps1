param(
    [string]$GameDir = 'D:\SteamLibrary\steamapps\common\ELDEN RING\Game',
    [string]$SourceScript = 'D:\Code\EldenRingStory\extraction\esd_decompiled_dlc\t000001000.py',
    [string]$BaseDir = 'D:\Code\EldenRingStory\extraction\raw\DLC',
    [string]$ChineseMenuFolder = 'D:\Code\EldenRingStory\extraction\dlc_msg\msg\zhocn\menu_dlc02-msgbnd-dcx',
    [string]$EsdTool = 'D:\Code\EldenRingStory\tools\ESDLang\Script\bin\Release\net6.0-windows\win-x64\esdtool.exe',
    [string]$WitchyBnd = 'D:\Code\EldenRingStory\tools\WitchyBND-3.0.1.0\WitchyBND.exe',
    [switch]$ReplaceExisting
)

$ErrorActionPreference = 'Stop'
throw 'Legacy grace-menu installer is retired. The native Map for Goblins archive supplies its own Site of Grace menu.'
if (Get-Process -Name eldenring -ErrorAction SilentlyContinue) {
    throw 'Exit ELDEN RING before installing the Site of Grace menu.'
}
foreach ($path in @($GameDir, $SourceScript, $BaseDir, $ChineseMenuFolder, $EsdTool, $WitchyBnd)) {
    if (-not (Test-Path -LiteralPath $path)) { throw "Missing prerequisite: $path" }
}

$source = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $SourceScript).Path)
$start = $source.IndexOf('def t000001000_x31():', [StringComparison]::Ordinal)
if ($start -lt 0) { throw 'The source lacks the expected Site of Grace menu function.' }
$end = $source.IndexOf('def t000001000_x32():', $start, [StringComparison]::Ordinal)
if ($end -lt 0) { throw 'The end of the Site of Grace menu function is missing.' }
$part = $source.Substring($start, $end - $start)
$eol = if ($part.Contains("`r`n")) { "`r`n" } else { "`n" }
$entry = '        AddTalkListData(99, 20000009, -1)'
$branch = '        else:' + $eol + '            """State 4,44"""' + $eol + '            assert t000001000_x83()'
if (-not $part.Contains($entry) -or -not $part.Contains($branch)) {
    throw 'The rest-menu structure changed; review it before patching.'
}
if ($part.Contains('GetTalkListEntryResult() == 98') -or $part.Contains('AddTalkListData(98,')) {
    throw 'Menu slot 98 is already in use.'
}
$part = $part.Replace($entry, '        AddTalkListData(98, 99009900, -1)' + $eol + $entry)
$part = $part.Replace($branch, ('        elif GetTalkListEntryResult() == 98:' + $eol +
    '            """State 49"""' + $eol +
    '            assert t000001000_x91()' + $eol + $branch))

# The order of these entries matches kGraceCategories in goblin_overlay.cpp.
$names = @('全部标记', '护符', '铃珠', '锻造石（高阶）', '锻造石（低阶）',
    '古龙锻造石', '灵药露滴', '黄金种子与圣杯露滴', '记忆石', '砥石刀', '幽影树碎片')
$submenu = [System.Text.StringBuilder]::new()
[void]$submenu.AppendLine('def t000001000_x91():')
[void]$submenu.AppendLine('    """Native map settings menu at a Site of Grace."""')
[void]$submenu.AppendLine('    CloseShopMessage()')
[void]$submenu.AppendLine('    ClearPreviousMenuSelection()')
[void]$submenu.AppendLine('    SetEventFlag(890991, FlagState.On)')
[void]$submenu.AppendLine('    assert not GetEventFlag(890991) or GetCurrentStateElapsedTime() > 2.0')
[void]$submenu.AppendLine('    while True:')
[void]$submenu.AppendLine('        ClearTalkListData()')
for ($i = 0; $i -lt $names.Count; $i++) {
    $flag = 890900 + $i
    $onText = 99009901 + $i * 2
    $offText = $onText + 1
    $row = $i + 1
    [void]$submenu.AppendLine("        if GetEventFlag($flag):")
    [void]$submenu.AppendLine("            AddTalkListData($row, $onText, -1)")
    [void]$submenu.AppendLine('        else:')
    [void]$submenu.AppendLine("            AddTalkListData($row, $offText, -1)")
}
[void]$submenu.AppendLine('        AddTalkListData(99, 20000009, -1)')
[void]$submenu.AppendLine('        ShowShopMessage(TalkOptionsType.Regular)')
[void]$submenu.AppendLine('        assert not (CheckSpecificPersonMenuIsOpen(1, 0) and not CheckSpecificPersonGenericDialogIsOpen(0))')
for ($i = 0; $i -lt $names.Count; $i++) {
    $flag = 890900 + $i
    $row = $i + 1
    $prefix = if ($i -eq 0) { 'if' } else { 'elif' }
    [void]$submenu.AppendLine("        $prefix GetTalkListEntryResult() == ${row}:")
    [void]$submenu.AppendLine("            if GetEventFlag($flag):")
    [void]$submenu.AppendLine("                SetEventFlag($flag, FlagState.Off)")
    [void]$submenu.AppendLine('            else:')
    [void]$submenu.AppendLine("                SetEventFlag($flag, FlagState.On)")
    [void]$submenu.AppendLine('            SetEventFlag(890992, FlagState.On)')
}
[void]$submenu.AppendLine('        else:')
[void]$submenu.AppendLine('            return 0')
$patched = $source.Substring(0, $start) + $part + $source.Substring($end) + "`n" + $submenu.ToString()

$game = (Resolve-Path -LiteralPath $GameDir).Path
$talkTarget = Join-Path $game 'mod\script\talk\m00_00_00_00.talkesdbnd.dcx'
$msgTarget = Join-Path $game 'mod\msg\zhocn\menu_dlc02.msgbnd.dcx'
foreach ($target in @($talkTarget, $msgTarget)) {
    if ((Test-Path -LiteralPath $target) -and -not $ReplaceExisting) {
        throw "A modded file already exists: $target. Merge its changes before replacing it."
    }
}

$work = Join-Path ([System.IO.Path]::GetTempPath()) ('KeyLootMap-grace-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
$inputPy = Join-Path $work 't000001000.py'
$outputTalk = Join-Path $work 'm00_00_00_00.talkesdbnd.dcx'
[System.IO.File]::WriteAllText($inputPy, $patched, [System.Text.UTF8Encoding]::new($false))
$toolDir = Split-Path -Parent (Resolve-Path -LiteralPath $EsdTool).Path
$toolRoot = (Resolve-Path -LiteralPath (Join-Path $toolDir '..\..\..\..\..')).Path
Push-Location $toolRoot
try {
    & $EsdTool -er -basedir $BaseDir -esddir 'script\talk' -i $inputPy -writebndfile $outputTalk | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $outputTalk)) {
        throw "ESDTool compilation failed (exit $LASTEXITCODE)."
    }
}
finally { Pop-Location }

$msgFolder = Join-Path $work 'menu_dlc02-msgbnd-dcx'
Copy-Item -LiteralPath $ChineseMenuFolder -Destination $msgFolder -Recurse
$fmgXml = Join-Path $msgFolder 'EventTextForTalk.fmg.xml'
$xml = [System.IO.File]::ReadAllText($fmgXml)
if ($xml.Contains('id="99009900"')) { throw 'FMG text ID 99009900 is already in use.' }
$newTexts = [System.Text.StringBuilder]::new()
[void]$newTexts.AppendLine('<text id="99009900">地图标记设置</text>')
for ($i = 0; $i -lt $names.Count; $i++) {
    $onText = 99009901 + $i * 2
    $offText = $onText + 1
    [void]$newTexts.AppendLine(('<text id="{0}">{1}：显示</text>' -f $onText, $names[$i]))
    [void]$newTexts.AppendLine(('<text id="{0}">{1}：隐藏</text>' -f $offText, $names[$i]))
}
$xml = $xml.Replace('</entries>', $newTexts.ToString() + '</entries>')
[System.IO.File]::WriteAllText($fmgXml, $xml, [System.Text.UTF8Encoding]::new($false))
& $WitchyBnd $fmgXml
if ($LASTEXITCODE -ne 0) { throw 'WitchyBND failed to pack EventTextForTalk.fmg.' }
& $WitchyBnd $msgFolder
if ($LASTEXITCODE -ne 0) { throw 'WitchyBND failed to pack menu_dlc02.msgbnd.dcx.' }
$outputMsg = Join-Path $work 'menu_dlc02.msgbnd.dcx'
if (-not (Test-Path -LiteralPath $outputMsg)) { throw 'Packed message archive missing.' }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
foreach ($pair in @(@($outputTalk, $talkTarget), @($outputMsg, $msgTarget))) {
    $from = $pair[0]
    $to = $pair[1]
    New-Item -ItemType Directory -Path (Split-Path -Parent $to) -Force | Out-Null
    if (Test-Path -LiteralPath $to) {
        Copy-Item -LiteralPath $to -Destination ($to + '.before-key-loot-map.' + $stamp + '.bak')
    }
    Copy-Item -LiteralPath $from -Destination $to -Force
    if ((Get-FileHash $from -Algorithm SHA256).Hash -ne (Get-FileHash $to -Algorithm SHA256).Hash) {
        throw "Installed file differs from the compiled file: $to"
    }
}
Write-Output "Grace menu: $talkTarget"
Write-Output "Chinese menu text: $msgTarget"
Write-Output "Temporary build: $work"
