"""Package prepared artifacts; never modify the game or infer gameplay verification."""
import argparse
import hashlib
import json
import shutil
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
DIST = REPO / 'dist/elden-ring'
BUILDS = ['6A96B418:05E0DA00', '6AABF7E7:05DFD600']


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest().upper()


def read_json(path):
    return json.loads(Path(path).read_text(encoding='utf-8-sig'))


def build(game, output):
    output.mkdir(parents=True, exist_ok=True)
    packages = []

    def package(ident, title, files, note, resource=False, absent=(), baseline=None):
        # A new staging directory prevents stale files leaking into later archives.
        with tempfile.TemporaryDirectory(prefix='modlab-package-') as work:
            root = Path(work)
            records = []
            for source, target, preserve, allowed in files:
                source = Path(source)
                if not source.is_file():
                    raise FileNotFoundError(source)
                destination = root / 'Game' / target
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, destination)
                records.append(dict(path=target, sha256=sha(destination), preserve=preserve,
                                    allowedExisting=allowed))
            manifest = dict(schema=1, id=ident, title=title, kind='resource' if resource else 'dll',
                            builds=[BUILDS[1]] if baseline else BUILDS,
                            vanillaRegulation=baseline, absent=list(absent), files=records,
                            distribution='local-only' if resource else 'standalone',
                            verification='Packaged existing binaries; no new gameplay verification.')
            (root / 'package.json').write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding='utf-8')
            shutil.copyfile(HERE / 'Manage-Package.ps1', root / 'Manage-Package.ps1')
            (root / '安装.cmd').write_text('@echo off\r\nchcp 65001 >nul\r\nset /p "game=请输入包含 eldenring.exe 的 Game 文件夹完整路径: "\r\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Manage-Package.ps1" -GameDirectory "%game%"\r\npause\r\n', encoding='utf-8')
            text = f'''# {title}

本包独立安装，不依赖本项目其他功能。请先解压整个 ZIP。

{'需要已配置的 Mod Engine 2，启用指向 mod 的资源目录；继续使用原有模组启动器。资源基于本机游戏，仅供本机备份使用，不公开分发。' if resource else '需要已安装 Elden Mod Loader，并用现有离线模组启动方式运行。仅创建 mods 文件夹不会加载 DLL。'}

安装：正常退出游戏后，双击“安装.cmd”，输入 Game 文件夹路径。安装器校验支持版本、文件哈希和资源冲突，保留已有配置，并输出备份路径。

也可运行：
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\\Manage-Package.ps1 -GameDirectory 'D:\\你的路径\\Game'
```
加 `-VerifyOnly` 只检查，不写入游戏。先前由本安装器安装的版本可用以下命令恢复（备份路径使用安装器输出的实际路径）：
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\\Manage-Package.ps1 -GameDirectory 'D:\\你的路径\\Game' -RestoreBackup 'D:\\实际备份目录'
```
恢复只处理本次更改文件；若文件被后续修改则停止。不会覆盖存档或角色状态。重复安装同一版本不创建无效备份。旧版 DLL 会备份后更新；同名资源不一致需合并，不强行覆盖。

手动安装：将包内 Game 目录的内容按原结构合入游戏 Game 目录。{'资源发生同名冲突时必须先合并，建议使用安装器。' if resource else '保留现有 INI；不要把整个包或 ZIP 直接丢入 mods。'}

{note}

本次仅整理与校验现有产物，未新增游戏内验证。DLL 支持已核验的 1.17.1 / EXE 2.7.2.0；新版本效果需游戏内确认。资源包以 package.json 中版本和原版参数哈希为准。
'''
            (root / 'README.md').write_text(text, encoding='utf-8-sig')
            license_dir = root / 'licenses'
            license_dir.mkdir()
            shutil.copyfile(REPO / 'third_party/MinHook/LICENSE.txt', license_dir / 'MinHook.txt')
            if ident == 'QuestNext':
                shutil.copyfile(DIST / 'quest-next/QuestNext-LICENSE.txt', license_dir / 'QuestNext.txt')
            archive = output / f'{ident}.zip'
            with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as z:
                for path in sorted(root.rglob('*')):
                    if path.is_file():
                        z.write(path, path.relative_to(root).as_posix())
            with zipfile.ZipFile(archive) as z:
                if z.testzip():
                    raise RuntimeError('Archive CRC failure')
                for f in records:
                    if hashlib.sha256(z.read('Game/' + f['path'])).hexdigest().upper() != f['sha256']:
                        raise RuntimeError('Archived payload mismatch')
            packages.append(dict(id=ident, title=title, archive=archive.name, sha256=sha(archive),
                                 files=len(records), localOnly=resource))
            print(f'{ident}: {len(records)} files -> {archive}')

    def f(source, target, preserve=False, allowed=()):
        return source, target, preserve, list(allowed)

    dlls = [
        ('CrimsonPool', '红瓶生命池', '已转换角色迁移时请另行保存 CrimsonPoolState.ini；包中不包含任何角色状态。可选配置在 Game 根目录。'),
        ('InfiniteFP', '无限 FP', '可选配置在 Game 根目录；无配置时默认开启。'),
        ('InfiniteLarvalTears', '泪滴幼体无限使用', '至少持有一个幼体才有效；柏克任务正常消耗。'),
        ('AutoSmithStones', '强化自动补购锻造石', '需先交付对应铃珠；缺口按商店价计费，排除古龙石和铃兰。'),
        ('GreatRuneAlways', '大卢恩自动生效', '需先取得、修复并装备大卢恩；不叠加所有大卢恩。'),
        ('WeaponBuildSort', '武器流派与能力需求排序', '在原生排序菜单末尾选择“流派／能力需求”。原生菜单效果仍需实测。'),
    ]
    for ident, title, note in dlls:
        files = [f(DIST / (ident + '.dll'), 'mods/' + ident + '.dll')]
        if ident in ('CrimsonPool', 'InfiniteFP'):
            files.append(f(REPO / 'elden-ring' / (ident + '.ini.example'), ident + '.ini', True))
        package(ident, title, files, note)

    # Base history translations are required in addition to the new guidance file.
    languages = game / 'mods/questlog_lang'
    files = [f(DIST / 'quest-next/erquestlog.dll', 'mods/erquestlog.dll')]
    for name in ('english.lang', 'schinese.lang'):
        files.append(f(languages / name, 'mods/questlog_lang/' + name))
    files.append(f(DIST / 'quest-next/questlog_next.lang', 'mods/questlog_lang/questlog_next.lang'))
    package('QuestNext', '未竟篇章：下一步', files,
            '附带英文、简体中文基础任务历史及简体中文下一步指引，无需预装 Quest Log。保留现有 erquestlog.ini。')

    report = read_json(DIST / 'player-air-jump/verification.json')
    hks = DIST / 'player-air-jump/action/script/c0000.hks'
    if sha(hks) != report['outputSha256'].upper():
        raise RuntimeError('Jump verification hash mismatch')
    package('PlayerAirJump', '人物无限多段跳',
            [f(hks, 'mod/action/script/c0000.hks')],
            '普通人物空中松开后再次按原跳跃键。与修改同一人物脚本的模组需合并。', resource=True)

    profiles = game / '.modlab/profiles'
    walls = read_json(profiles / 'wall-hints.json')['Files']
    if len(walls) != 18:
        raise RuntimeError('Expected 18 wall resources')
    files = []
    for entry in walls:
        relative = entry['Relative'].replace('\\', '/')
        if not relative.startswith(('mod/event/', 'mod/asset/')) or '..' in relative:
            raise RuntimeError('Unexpected wall profile path')
        source = game / entry['OnFile']
        if sha(source) != entry['OnHash']:
            raise RuntimeError('Wall snapshot hash mismatch')
        files.append(f(source, relative, allowed=[entry['OffHash']] if entry['OffHash'] else []))
    package('WallHints', '隐藏墙发光提示', files,
            '仅包含墙面事件和模型，不包含大卢恩 DLL 或地图参数。现有同名事件、模型需合并。', resource=True)

    mapping = read_json(profiles / 'key-loot-map.json')['Files'][0]
    source = game / mapping['OnFile']
    if sha(source) != mapping['OnHash'] or sha(game / 'regulation.bin') != mapping['OffHash']:
        raise RuntimeError('Map profile does not match current vanilla regulation')
    files = [f(source, 'mod/regulation.bin', allowed=[mapping['OffHash']])]
    for relative in ('menu/02_120_worldmap.gfx', 'script/talk/m00_00_00_00.talkesdbnd.dcx',
                     'msg/engus/menu_dlc02.msgbnd.dcx', 'msg/engus/item_dlc02.msgbnd.dcx',
                     'msg/zhocn/menu_dlc02.msgbnd.dcx', 'msg/zhocn/item_dlc02.msgbnd.dcx'):
        files.append(f(game / 'mod' / relative, 'mod/' + relative))
    package('KeyLootMap', '关键物品地图标记', files,
            '当前 2653 个关键物品标记与中文菜单；进入赐福“地图标记设置”开启类别。其他 regulation 模组必须合并。',
            resource=True, absent=['mods/MapForGoblins.dll'], baseline=mapping['OffHash'])
    (output / 'index.json').write_text(json.dumps(packages, ensure_ascii=False, indent=2), encoding='utf-8')
    (output / 'SHA256SUMS.txt').write_text(''.join(p['sha256'] + '  ' + p['archive'] + '\n' for p in packages), encoding='ascii')
    rows = '\n'.join(f"| {p['title']} | {p['archive']} | {'本机自用资源包' if p['localOnly'] else '独立 DLL 包'} |" for p in packages)
    (output / 'README.md').write_text('# 法环独立安装包\n\n每包先解压，再运行安装.cmd，或按 Game 目录结构手动复制。加载器需自行安装。\n\n| 功能 | 包 | 类型 |\n| --- | --- | --- |\n' + rows + '\n\n资源包包含本机游戏资源，仅用于本机备份，不公开分发。DLL 包包含已有二进制及第三方许可证。每包有独立安装、只读检查和按备份恢复入口。\n', encoding='utf-8-sig')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--game', type=Path, default=Path(r'D:\SteamLibrary\steamapps\common\ELDEN RING\Game'))
    parser.add_argument('--output', type=Path, default=DIST / 'packages-local')
    args = parser.parse_args()
    build(args.game.resolve(), args.output.resolve())
