param(
    [string]$GameDir = 'D:\SteamLibrary\steamapps\common\ELDEN RING\Game',
    [string]$ModSource = (Join-Path $env:TEMP 'map-for-goblins-v1.17-official\Map for Goblins v1.17'),
    [Parameter(Mandatory = $true)][string]$MergedRegulation,
    [string]$WitchyBnd = 'D:\Code\EldenRingStory\tools\WitchyBND-3.0.1.0\WitchyBND.exe',
    [string]$EsdTool = 'D:\Code\EldenRingStory\tools\ESDLang\Script\bin\Release\net6.0-windows\win-x64\esdtool.exe',
    [string]$Python = 'python'
)

$ErrorActionPreference = 'Stop'
if (Get-Process -Name eldenring -ErrorAction SilentlyContinue) { throw 'Exit ELDEN RING before installation.' }
foreach ($path in @($GameDir, $ModSource, $MergedRegulation, $WitchyBnd, $EsdTool, $Python)) {
    if (-not (Test-Path -LiteralPath $path)) { throw "Missing prerequisite: $path" }
}
$game = (Resolve-Path -LiteralPath $GameDir).Path
$source = (Resolve-Path -LiteralPath $ModSource).Path
$mod = Join-Path $game 'mod'
$work = Join-Path ([System.IO.Path]::GetTempPath()) ('MapForGoblins-native-merge-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

function BackupAndCopy([string]$From, [string]$To) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $To) -Force | Out-Null
    if (Test-Path -LiteralPath $To) {
        $old = (Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash
        $new = (Get-FileHash -LiteralPath $From -Algorithm SHA256).Hash
        if ($old -eq $new) { return }
        Copy-Item -LiteralPath $To -Destination ($To + '.before-native-map.' + $stamp + '.bak')
    }
    Copy-Item -LiteralPath $From -Destination $To -Force
    if ((Get-FileHash -LiteralPath $From -Algorithm SHA256).Hash -ne
        (Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash) { throw "Verification failed: $To" }
}

function UnpackFmg([string]$ArchiveFolder, [string]$FmgName) {
    $file = Join-Path $ArchiveFolder ($FmgName + '.fmg')
    InvokeWitchy $file
    if (-not (Test-Path -LiteralPath ($file + '.xml'))) { throw "Could not unpack $file" }
}

function InvokeWitchy([string]$InputFile) {
    # WitchyBND 3.0.1 sometimes raises a console-key exception after writing
    # its output when launched without an interactive console.
    $ErrorActionPreference = 'Continue'
    & $WitchyBnd $InputFile 2>$null | Out-Null
}

function MergeAddedTexts([string]$OfficialXml, [string]$ChineseXml, [hashtable]$Translations) {
    [xml]$official = [System.IO.File]::ReadAllText($OfficialXml)
    [xml]$chinese = [System.IO.File]::ReadAllText($ChineseXml)
    $existing = @{}
    foreach ($entry in $chinese.fmg.entries.text) { $existing[$entry.id] = $true }
    $additions = [System.Text.StringBuilder]::new()
    $count = 0
    foreach ($entry in $official.fmg.entries.text) {
        if ($existing.ContainsKey($entry.id)) { continue }
        $entryCopy = $entry.CloneNode($true)
        if ($Translations.ContainsKey($entry.id)) { $entryCopy.InnerText = $Translations[$entry.id] }
        [void]$additions.AppendLine($entryCopy.OuterXml)
        $count++
    }
    $xml = [System.IO.File]::ReadAllText($ChineseXml)
    if (-not $xml.Contains('</entries>')) { throw "Invalid FMG XML: $ChineseXml" }
    $xml = $xml.Replace('</entries>', $additions.ToString() + '</entries>')
    [System.IO.File]::WriteAllText($ChineseXml, $xml, [System.Text.UTF8Encoding]::new($false))
    Write-Output "Merged $count new texts into $(Split-Path -Leaf $ChineseXml)"
}

$translations = @{
    '50000000' = '地图标记设置'; '50000001' = '返回'; '50000002' = '显示'; '50000003' = '隐藏'
    '50000004' = '<font color="#ad3723">显示全部内容</font>'
    '50000005' = '<font color="#ad3723">隐藏全部内容</font>'
    '50000006' = '<font color="#ad3723">隐藏尚不可获取的物品</font>'
    '50000007' = '<font color="#ad3723">全部显示</font>'
    '50000008' = '<font color="#ad3723">全部隐藏</font>'
    '50000100' = '赐福'; '50000101' = '头目'; '50000102' = '特殊掉落物'; '50000103' = '敌对NPC'
    '50000104' = '小恶魔雕像'; '50000105' = '粪金龟'; '50000106' = '地点'; '50000107' = '流浪商人'
    '50000108' = '可拾取物'; '50000109' = '重要及特殊物品'; '50000110' = '地图碎片'
    '50000111' = '魔石剑钥匙'; '50000112' = '死根'; '50000113' = '温床的诅咒'
    '50000114' = '砥石刀'; '50000115' = '铃珠'; '50000116' = '魔法卷轴'
    '50000117' = '祷告书'; '50000118' = '制作笔记'; '50000119' = '记忆石'
    '50000120' = '灵药露滴'; '50000121' = '龟裂壶'; '50000122' = '仪式壶'
    '50000123' = '大龟裂壶'; '50000124' = '调香瓶'; '50000125' = '失力战灰'
    '50000126' = '泪滴幼体'; '50000127' = '星星泪滴'; '50000128' = '石剑钥匙'
    '50000129' = '绘画'; '50000130' = '肢体动作'; '50000131' = '其他重要物品'
    '50000132' = '强化材料'; '50000133' = '圣杯瓶强化'; '50000134' = '锻造石'
    '50000135' = '失色锻造石'; '50000136' = '铃兰'; '50000137' = '幽影树碎片'
    '50000138' = '灵灰'; '50000139' = '武器'; '50000140' = '防具'; '50000141' = '护符'
    '50000142' = '骨灰'; '50000143' = '战灰'; '50000144' = '魔法'; '50000145' = '祷告'
    '50000146' = '消耗品'; '50000147' = '卢恩弯弧'; '50000148' = '星光碎片'
    '50000149' = '可使用卢恩'; '50000150' = '投掷道具'; '50000151' = '增益消耗品'
    '50000152' = '苔药与肥皂'; '50000153' = '其他消耗品'; '50000154' = '箭矢与弩箭'
    '50000155' = '制作材料'; '50000156' = '多人游戏道具'; '50000157' = '装备及其他特殊物品'
    '50000158' = '古龙石／大朵铃兰／龙心脏'; '50000159' = '其他锻造石与铃兰'
    '50000160' = '黄金卢恩／卢恩弯弧／星光碎片'; '50000161' = '其他消耗品与制作材料'
    '50000170' = '古龙岩锻造石'; '50000180' = '失色古龙岩锻造石'
    '50000194' = '稀人卢恩'; '50000200' = '王之卢恩'; '50000201' = '破碎卢恩'
    '50000209' = '无名英雄卢恩'; '50000210' = '玛莉卡卢恩'
    '50000211' = '灵魂气流'; '50000212' = '生肉丸与活壶碎片'
    '50000213' = '聚灵池'; '50000215' = '稀有材料采集点'
    '50000216' = '墓地铃兰'; '50000217' = '灵依墓地铃兰'
    '50000218' = '亚缇莉亚叶'; '50000219' = '蚁酸石'; '50000220' = '碎石'
    '50000221' = '托莉娜睡莲'; '50000222' = '米凯拉睡莲'; '50000223' = '圣血木芽'
    '50000224' = '黄色余火'; '50000225' = '金色蜈蚣'
    '50000235' = '大朵墓地铃兰'; '50000245' = '大朵灵依墓地铃兰'
    '50000246' = '锐利碎石'; '50000247' = '蜜血木芽'; '50000248' = '受赐骨片'
    '50000249' = '龙热花'; '50000250' = '神人血木芽'; '50000251' = '仿指虫'
    '50000252' = '拟声物品'; '50000253' = '其他多人游戏道具'
    '50000254' = '腐败蝶'; '50000255' = '初生蝶'
    '50000256' = '王城罗德尔（仅隐藏）'; '50000257' = '仪典镇奥缇那（仅隐藏）'
}
for ($i = 1; $i -le 8; $i++) { $translations[(50000161 + $i).ToString()] = "锻造石【$i】" }
for ($i = 1; $i -le 9; $i++) { $translations[(50000170 + $i).ToString()] = "失色锻造石【$i】" }
for ($i = 1; $i -le 13; $i++) { $translations[(50000180 + $i).ToString()] = "黄金卢恩【$i】" }
for ($i = 1; $i -le 5; $i++) { $translations[(50000194 + $i).ToString()] = "英雄卢恩【$i】" }
for ($i = 1; $i -le 7; $i++) { $translations[(50000201 + $i).ToString()] = "幽影之地卢恩【$i】" }
for ($i = 1; $i -le 9; $i++) {
    $translations[(50000225 + $i).ToString()] = "墓地铃兰【$i】"
    $translations[(50000235 + $i).ToString()] = "灵依墓地铃兰【$i】"
}

foreach ($spec in @(
    @('menu_dlc02', 'EventTextForTalk', $translations),
    @('item_dlc02', 'PlaceName', @{})
)) {
    $archiveName, $fmgName, $lookup = $spec
    $officialFolder = Join-Path (Join-Path $source 'msg\engus') ($archiveName + '-msgbnd-dcx')
    $officialBnd = Join-Path (Join-Path $source 'msg\engus') ($archiveName + '.msgbnd.dcx')
    if (-not (Test-Path -LiteralPath $officialFolder)) { InvokeWitchy $officialBnd }
    UnpackFmg $officialFolder $fmgName
    $currentBnd = Join-Path $mod ('msg\zhocn\' + $archiveName + '.msgbnd.dcx')
    if (-not (Test-Path -LiteralPath $currentBnd)) { throw "Existing Chinese message archive missing: $currentBnd" }
    $workBnd = Join-Path $work ($archiveName + '.msgbnd.dcx')
    Copy-Item -LiteralPath $currentBnd -Destination $workBnd
    InvokeWitchy $workBnd
    $workFolder = Join-Path $work ($archiveName + '-msgbnd-dcx')
    UnpackFmg $workFolder $fmgName
    $officialXml = Join-Path $officialFolder ($fmgName + '.fmg.xml')
    $chineseXml = Join-Path $workFolder ($fmgName + '.fmg.xml')
    MergeAddedTexts $officialXml $chineseXml $lookup
    if ($archiveName -eq 'menu_dlc02') {
        $englishWorkBnd = Join-Path $work 'menu_dlc02.engus.msgbnd.dcx'
        Copy-Item -LiteralPath $officialBnd -Destination $englishWorkBnd
        InvokeWitchy $englishWorkBnd
        $englishWorkFolder = Join-Path $work 'menu_dlc02-engus-msgbnd-dcx'
        UnpackFmg $englishWorkFolder $fmgName
        $englishWorkXml = Join-Path $englishWorkFolder ($fmgName + '.fmg.xml')

        $talkSource = Join-Path $source 'script\talk\m00_00_00_00.talkesdbnd.dcx'
        $decompiled = Join-Path $work 'decompiled'
        New-Item -ItemType Directory -Path $decompiled | Out-Null
        $toolRoot = (Resolve-Path -LiteralPath (Join-Path (Split-Path -Parent $EsdTool) '..\..\..\..\..')).Path
        Push-Location $toolRoot
        try {
            & $EsdTool -er -basedir $source -esddir 'script\talk' -i $talkSource -writepy (Join-Path $decompiled '%e.py') | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "ESDTool decompilation failed (exit $LASTEXITCODE)." }
        }
        finally { Pop-Location }
        $patchedPy = Join-Path $work 't000001000.py'
        & $Python (Join-Path $PSScriptRoot 'Patch-GoblinMenu.py') `
            --source (Join-Path $decompiled 't000001000.py') --output $patchedPy `
            --chinese $chineseXml --english $englishWorkXml
        if ($LASTEXITCODE -ne 0) { throw "Goblin menu patch failed (exit $LASTEXITCODE)." }
        $patchedTalk = Join-Path $work 'm00_00_00_00.talkesdbnd.dcx'
        Push-Location $toolRoot
        try {
            & $EsdTool -er -basedir $source -esddir 'script\talk' -i $patchedPy -writebndfile $patchedTalk | Out-Null
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $patchedTalk)) {
                throw "ESDTool compilation failed (exit $LASTEXITCODE)."
            }
        }
        finally { Pop-Location }
        InvokeWitchy $englishWorkXml
        InvokeWitchy $englishWorkFolder
        BackupAndCopy $englishWorkBnd (Join-Path $mod 'msg\engus\menu_dlc02.msgbnd.dcx')
    }
    InvokeWitchy $chineseXml
    InvokeWitchy $workFolder
    if (-not (Test-Path -LiteralPath $workBnd)) { throw "Could not repack: $workBnd" }
    BackupAndCopy $workBnd $currentBnd
    if ($archiveName -ne 'menu_dlc02') {
        BackupAndCopy $officialBnd (Join-Path $mod ('msg\engus\' + $archiveName + '.msgbnd.dcx'))
    }
}

foreach ($relative in @('menu\02_120_worldmap.gfx')) {
    BackupAndCopy (Join-Path $source $relative) (Join-Path $mod $relative)
}
BackupAndCopy $patchedTalk (Join-Path $mod 'script\talk\m00_00_00_00.talkesdbnd.dcx')
BackupAndCopy $MergedRegulation (Join-Path $mod 'regulation.bin')

$dll = Join-Path $game 'mods\MapForGoblins.dll'
if (Test-Path -LiteralPath $dll) {
    Rename-Item -LiteralPath $dll -NewName ('MapForGoblins.dll.disabled-native-' + $stamp)
}
Write-Output "Native Map for Goblins installed in $mod"
Write-Output "Working directory: $work"
