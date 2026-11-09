"""Patch a borrowed widget colour in Mods Menu 0.5.1 into an owned value.

This intentionally contains only the small change, not the third-party mod.
The original file hash must match the version investigated in this workspace.
"""
from pathlib import Path
import hashlib
import sys

STOCK_SHA256 = '753544cf712f8790d9b9e409380499cca0fef5de6895cec88276126604605e9a'
OLD = '                S.classes = { row, header, slider, light: r.DefaultColor }; // light: a focused header\'s label'
NEW = '''                // r is a temporary probe widget, which Unreal may garbage collect.
                // The property wrapper can borrow r's memory: preserve values, not
                // that wrapper, for later header focus changes.
                const sourceLight = r.DefaultColor;
                const sourceRGB = sourceLight.SpecifiedColor;
                const light = new UE.SlateColor(
                    new UE.LinearColor(sourceRGB.R, sourceRGB.G, sourceRGB.B, sourceRGB.A),
                    sourceLight.ColorUseRule);
                S.classes = { row, header, slider, light }; // owned focused-header colour'''

def patch(raw: bytes) -> bytes:
    digest=hashlib.sha256(raw).hexdigest()
    if digest != STOCK_SHA256:
        raise ValueError(f'Unexpected source SHA-256 {digest}; refusing to change another version')
    source=raw.decode('utf-8')
    if source.count(OLD)!=1:
        raise ValueError('Expected original probe statement exactly once')
    # Retain the file's newline format when adding lines.
    newline='\r\n' if '\r\n' in source else '\n'
    return source.replace(OLD,NEW.replace('\n',newline),1).encode('utf-8')

if __name__ == '__main__':
    if len(sys.argv)!=3:
        raise SystemExit('usage: patch.py SOURCE OUTPUT')
    src,dst=map(Path,sys.argv[1:])
    if src.resolve()==dst.resolve():
        raise SystemExit('source and output must be distinct; install after verification')
    result=patch(src.read_bytes())
    dst.parent.mkdir(parents=True,exist_ok=True)
    dst.write_bytes(result)
    print('Patched SHA-256:',hashlib.sha256(result).hexdigest())
