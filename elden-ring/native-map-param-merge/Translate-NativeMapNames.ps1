param(
    [Parameter(Mandatory = $true)][string]$EnglishPlaceName,
    [Parameter(Mandatory = $true)][string]$ChinesePlaceName,
    [string]$BilingualRoot = 'D:\Code\EldenRingStory\extraction\dlc_msg\msg',
    [string]$Report = ''
)

$ErrorActionPreference = 'Stop'
$englishRoot = Join-Path $BilingualRoot 'engus'
$chineseRoot = Join-Path $BilingualRoot 'zhocn'
$translations = @{}
$ambiguous = @{}
foreach ($enFile in Get-ChildItem $englishRoot -Recurse -Filter '*Name*.fmg.xml') {
    $relative = $enFile.FullName.Substring($englishRoot.Length).TrimStart('\')
    $zhFile = Join-Path $chineseRoot $relative
    if (-not (Test-Path -LiteralPath $zhFile)) { continue }
    [xml]$en = [System.IO.File]::ReadAllText($enFile.FullName)
    [xml]$zh = [System.IO.File]::ReadAllText($zhFile)
    $zhIds = @{}
    foreach ($entry in $zh.fmg.entries.text) { $zhIds[$entry.id] = $entry.InnerText }
    foreach ($entry in $en.fmg.entries.text) {
        $key = $entry.InnerText.Trim()
        if (-not $key -or $key -eq '%null%' -or -not $zhIds.ContainsKey($entry.id)) { continue }
        $value = $zhIds[$entry.id]
        if (-not $value -or $value -eq '%null%') { continue }
        if ($translations.ContainsKey($key) -and $translations[$key] -ne $value) {
            $ambiguous[$key] = $true
        } else {
            $translations[$key] = $value
        }
    }
}
foreach ($key in $ambiguous.Keys) { $translations.Remove($key) }

# Labels added by Map for Goblins that have no exact official item-name equivalent.
$custom = @{
    'Dragonbane Talisman' = '龙克制护符'
    'Godskin Ward' = '神皮防护'
    "Kale's Bell Bearing" = '咖列的铃珠'
    'Map: Ainsel' = '地图：安瑟尔河'
    "Marika's Golden Siigl" = '玛莉卡的黄金烙印'
    "Nomadic Merchant's Bell Bearing [11]" = '流浪商人的铃珠〔11〕'
    'None' = '无'
    'Sanguine Noble Bracelets' = '鲜血贵族腕套'
    'Sanguine Noble Trousers' = '鲜血贵族长裤'
    "Varre's Bouquet" = '梵雷的花束'
    'Voidbane Talisman' = '虚空克制护符'
    'Warp to Sellia Crystal Tunnel' = '传送至瑟利亚结晶坑道'
    'Carian Study Hall (Inverted)' = '卡利亚书斋（颠倒）'
    '(Only at Night)' = '（仅限夜晚）'
    '(Only when the festival is not active)' = '（仅限祭典未举办时）'
    '(Only after Thops moves to Academy of Raya Lucaria)' = '（须待托普斯前往雷亚卢卡利亚魔法学院）'
    '(Only in Evergaol)' = '（仅在封印监牢中）'
    '(Requires Fia and Cursemark of Death)' = '（需要菲雅与死亡咒痕）'
    '(Breakable Statue)' = '（可击碎的雕像）'
    '(Requires Discarded Palace Key)' = '（需要被丢弃的王室钥匙）'
    'Imp Statue (1 Key)' = '小恶魔雕像（需要1把石剑钥匙）'
    'Imp Statue (2 Keys)' = '小恶魔雕像（需要2把石剑钥匙）'
    'Imp Statue (1 Imbued Key)' = '小恶魔雕像（需要1把魔石剑钥匙）'
    "(Requires Yura's death)" = '（需要尤拉死亡）'
    "(Requires Tanith's death)" = '（需要塔妮丝死亡）'
    '(First Defeat Location)' = '（首次击败地点）'
    '(Second Defeat Location)' = '（第二次击败地点）'
    'Leyndell, Royal/Ashen Capital' = '王城／灰城罗德尔'
    "(Requires Irina and Edgar's Questline)" = '（需要伊蕾娜与艾德格的支线）'
    'Spiritspring' = '灵魂气流'
    'Sealed' = '已封印'
    'Spiritspring Seal' = '灵魂气流封印'
    '(Requires access to Enir-Ilim)' = '（需要抵达艾尼尔·伊利姆）'
    '(Requires Law of Regression)' = '（需要回归性原理）'
    'Teardrop Scarab' = '粪金龟'
    "Mad Tongue Alberich: Taunter's Tongue" = '发狂之舌阿尔佩利希：嘲弄者舌头'
    'Noble Sorcerer' = '贵族魔法师'
    'Banished Knight' = '失乡骑士'
    'Alabaster Lord' = '白王'
    'Godrick Knight' = '葛瑞克骑士'
    'Lion Guardian' = '狮子守卫'
    'Demi-Human Queen' = '亚人女王'
    'Glintstone Dragon' = '辉石龙'
    'Leyndell Knight' = '罗德尔骑士'
    'Knight Troll' = '骑士巨人'
    'Battlemage' = '战场魔法师'
    'Omen Monstrosity' = '恶兆怪物'
    'Fire Prelate' = '火焰主教'
    'Ancient Dragon' = '古龙'
    'Giant Ant' = '巨蚁'
    'Giant Silver Tear' = '巨大银色泪滴'
    'Ancestral Follower' = '祖灵之民'
    'Withered Astel' = '枯萎的艾丝缇'
    'Ancestral Follower Shaman' = '祖灵之民祭司'
    'Thorn Sorcerer' = '荆棘魔法师'
    'Troll' = '巨人'
    'Wandering Noble' = '流浪贵族'
    'Elder Woman-Bat' = '年迈女蝙蝠'
    'Fingercreeper' = '手指虫'
    'Flame Chariot' = '火焰战车'
    'Living Jar' = '活壶'
    'Chariot' = '战车'
    "Fia's Champions" = '菲雅的英雄'
    'Balloon' = '气球'
    'Crystal Crab' = '结晶蟹'
    'Elder Dragon Greyoll' = '老龙桂奥尔'
    'Commoner' = '平民'
    'Large Inquisitor' = '大型拷问官'
    'Horned Warrior' = '角人战士'
    'Fire Knight' = '火焰骑士'
    'Large Putrid Flesh' = '大型腐败肉块'
    'Large Bigmouth Imp' = '大型大嘴小恶魔'
    'Furnace Golem' = '火炉魔像'
    'Bloodfiend' = '血怪'
    'Crucible Knight Devonia' = '熔炉骑士德沃尼亚'
    'Albinauric Archer' = '白金之子射手'
    'Black Knight' = '黑骑士'
    'Aging Untouchable' = '老化的不可触碰者'
    'Giant Crayfish' = '巨型虾'
}
$byId = @{
    '9015300' = '兽爪'
    '9205011' = '- 野兽爪'
    '9205024' = '- 癫狂皮手套'
    '9250207' = '癫狂之手'
}

[xml]$source = [System.IO.File]::ReadAllText($EnglishPlaceName)
[xml]$target = [System.IO.File]::ReadAllText($ChinesePlaceName)
$sourceById = @{}
foreach ($entry in $source.fmg.entries.text) { $sourceById[$entry.id] = $entry.InnerText }
$unmatched = [System.Collections.Generic.List[string]]::new()
$changed = 0
foreach ($entry in $target.fmg.entries.text) {
    if (-not $sourceById.ContainsKey($entry.id)) { continue }
    $english = $sourceById[$entry.id]
    if ($english -eq '%null%') { continue }
    if ($byId.ContainsKey($entry.id)) {
        if ($entry.InnerText -ne $byId[$entry.id]) { $entry.InnerText = $byId[$entry.id]; $changed++ }
        continue
    }
    $prefix = ''
    $body = $english.Trim()
    if ($body -match '^((?:-\s*)?(?:\d+\s+)?)') {
        $prefix = $Matches[1]
        $body = $body.Substring($prefix.Length)
    }
    $suffix = ''
    if ($body -match '(\s*\+\d+)$') {
        $suffix = $Matches[1]
        $body = $body.Substring(0, $body.Length - $suffix.Length)
    }
    if ($translations.ContainsKey($body)) { $chinese = $translations[$body] }
    elseif ($custom.ContainsKey($body)) { $chinese = $custom[$body] }
    else {
        $unmatched.Add("$($entry.id)`t$english")
        continue
    }
    $translated = $prefix + $chinese + $suffix
    if ($entry.InnerText -ne $translated) { $entry.InnerText = $translated; $changed++ }
}
if ($Report) { [System.IO.File]::WriteAllLines($Report, $unmatched, [System.Text.UTF8Encoding]::new($true)) }
$target.Save($ChinesePlaceName)
Write-Output "Translated: $changed; Unmatched: $($unmatched.Count); Ambiguous official names skipped: $($ambiguous.Count)"
$unmatched | Select-Object -First 30
