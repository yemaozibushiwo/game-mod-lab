"""Exercise shipped PowerShell installers in isolated synthetic Game folders."""
import json
import ctypes
import shutil
import struct
import subprocess
import tempfile
import zipfile
from pathlib import Path

from build_packages import DIST, sha

PACKAGES = DIST / 'packages-local'
REAL_GAME = Path(r'D:\SteamLibrary\steamapps\common\ELDEN RING\Game')
checks = 0


def check(condition, message):
    global checks
    assert condition, message
    checks += 1


def run(package, game, *args, ok=True):
    result = subprocess.run(['powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass',
                             '-File', str(package / 'Manage-Package.ps1'),
                             '-GameDirectory', str(game), *map(str, args)], capture_output=True)
    check((result.returncode == 0) == ok,
          result.stdout.decode(errors='replace') + result.stderr.decode(errors='replace'))
    return result


def tree(root):
    return {p.relative_to(root).as_posix(): sha(p) for p in root.rglob('*') if p.is_file()}


with tempfile.TemporaryDirectory(prefix='modlab-package-tests-') as work:
    work = Path(work)
    for entry in json.loads((PACKAGES / 'index.json').read_text(encoding='utf-8')):
        package = work / entry['id']
        package.mkdir()
        archive = PACKAGES / entry['archive']
        check(sha(archive) == entry['sha256'], 'Archive checksum')
        with zipfile.ZipFile(archive) as z:
            check(z.testzip() is None, 'ZIP CRC')
            z.extractall(package)
        manifest = json.loads((package / 'package.json').read_text(encoding='utf-8'))
        game = work / (entry['id'] + '-game')
        game.mkdir()
        # Minimal PE metadata for version checking, never executed.
        exe = bytearray(512)
        struct.pack_into('<I', exe, 0x3c, 0x80)
        struct.pack_into('<I', exe, 0x88, 0x6AABF7E7)
        struct.pack_into('<I', exe, 0x80 + 24 + 56, 0x05DFD600)
        (game / 'eldenring.exe').write_bytes(exe)
        (game / 'config_eldenring.toml').write_text('mods = [{ enabled = true, name = "default", path = "mod" }]')
        if manifest['vanillaRegulation']:
            shutil.copyfile(REAL_GAME / 'regulation.bin', game / 'regulation.bin')
            (game / 'mod').mkdir()
            shutil.copyfile(REAL_GAME / 'regulation.bin', game / 'mod/regulation.bin')
        if manifest['kind'] == 'dll':
            previous = game / manifest['files'][0]['path']
            previous.parent.mkdir(parents=True, exist_ok=True)
            previous.write_bytes(b'previous DLL version')
        before = tree(game)
        run(package, game, '-VerifyOnly')
        check(tree(game) == before, 'VerifyOnly must not write')
        run(package, game)
        for f in manifest['files']:
            check(sha(game / f['path']) == f['sha256'], 'Installed payload hash')
        receipts = list(game.glob('.modlab/packages/*/*/installation.json'))
        check(len(receipts) == 1, 'One installation backup')
        run(package, game)
        check(len(list(game.glob('.modlab/packages/*/*/installation.json'))) == 1, 'Reinstall is a no-op')
        run(package, game, '-RestoreBackup', receipts[0].parent, '-VerifyOnly')
        run(package, game, '-RestoreBackup', receipts[0].parent)
        check({p: h for p, h in tree(game).items() if not p.startswith('.modlab/')} == before,
              'Restore original files exactly')

        # Tampering is detected before installing any payload.
        first = package / 'Game' / manifest['files'][0]['path']
        saved = first.read_bytes()
        first.write_bytes(b'tampered')
        snapshot = tree(game)
        run(package, game, ok=False)
        check(tree(game) == snapshot, 'Corrupt payload causes no writes')
        first.write_bytes(saved)

        # Unknown resource collisions must not overwrite another mod.
        if manifest['kind'] == 'resource':
            collision = game / manifest['files'][0]['path']
            collision.parent.mkdir(parents=True, exist_ok=True)
            collision.write_bytes(b'another mod')
            snapshot = tree(game)
            run(package, game, ok=False)
            check(tree(game) == snapshot, 'Resource conflict causes no writes')
            collision.unlink()

        # Custom INI survives installation and restore.
        settings = [f for f in manifest['files'] if f['preserve']]
        for f in settings:
            (game / f['path']).write_bytes(b'[custom]\r\nEnabled=0\r\n')
        run(package, game)
        latest = sorted(game.glob('.modlab/packages/*/*/installation.json'))[-1]
        for f in settings:
            check((game / f['path']).read_bytes() == b'[custom]\r\nEnabled=0\r\n', 'Preserve existing INI')
        # Refuse restore when a later tool has changed an installed file.
        changed = game / manifest['files'][0]['path']
        saved = changed.read_bytes()
        changed.write_bytes(b'later edit')
        snapshot = tree(game)
        run(package, game, '-RestoreBackup', latest.parent, ok=False)
        check(tree(game) == snapshot, 'Restore refuses later edits')
        changed.write_bytes(saved)
        run(package, game, '-RestoreBackup', latest.parent)

        if entry['id'] == 'QuestNext':
            # Deny writing a later file after the first DLL has been updated.
            # The first file must be rolled back even when the failed file stays locked.
            locked_path = game / manifest['files'][2]['path']
            locked_path.parent.mkdir(parents=True, exist_ok=True)
            locked_path.write_bytes(b'old language')
            kernel = ctypes.WinDLL('kernel32', use_last_error=True)
            kernel.CreateFileW.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.c_uint32,
                                          ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p]
            kernel.CreateFileW.restype = ctypes.c_void_p
            kernel.CloseHandle.argtypes = [ctypes.c_void_p]
            handle = kernel.CreateFileW(str(locked_path), 0x80000000, 1, None, 3, 0, None)
            check(handle not in (None, ctypes.c_void_p(-1).value), 'Lock fixture')
            try:
                snapshot = {p: h for p, h in tree(game).items() if not p.startswith('.modlab/')}
                run(package, game, ok=False)
                check({p: h for p, h in tree(game).items() if not p.startswith('.modlab/')} == snapshot,
                      'Failed multi-file install rolls back earlier writes')
            finally:
                kernel.CloseHandle(handle)

        if manifest['vanillaRegulation']:
            original = (game / 'regulation.bin').read_bytes()
            (game / 'regulation.bin').write_bytes(b'other game patch')
            run(package, game, '-VerifyOnly', ok=False)
            (game / 'regulation.bin').write_bytes(original)

        # A traversal entry must fail before any external file can be touched.
        manifest_path = package / 'package.json'
        original_manifest = manifest_path.read_bytes()
        manifest['files'][0]['path'] = '../escaped.dll'
        manifest_path.write_text(json.dumps(manifest), encoding='utf-8')
        run(package, game, '-VerifyOnly', ok=False)
        check(not (work / 'escaped.dll').exists(), 'Traversal rejected')
        manifest_path.write_bytes(original_manifest)

        # Reject unsupported versions even if all payload hashes are valid.
        exe[0x88:0x8c] = b'\x00' * 4
        (game / 'eldenring.exe').write_bytes(exe)
        run(package, game, '-VerifyOnly', ok=False)
        print('PASS', entry['id'])

        # Read-only preflight against the real installed game after fixture tests.
        before_real = tree(REAL_GAME / '.modlab')
        run(package, REAL_GAME, '-VerifyOnly')
        check(tree(REAL_GAME / '.modlab') == before_real, 'Real preflight does not change manager state')

print(f'{checks} checks passed; real game installation untouched.')
