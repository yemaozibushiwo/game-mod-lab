"""Generate exact named/ordinal DWM exports from this machine's system DLL."""
from pathlib import Path
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'build/pbz-research/debug-python'))
import pefile
dest=ROOT/'build/pbz-delayed-loader'
dest.mkdir(parents=True,exist_ok=True)
pe=pefile.PE(r'C:\Windows\System32\dwmapi.dll')
symbols=sorted(pe.DIRECTORY_ENTRY_EXPORT.symbols,key=lambda s:s.ordinal)
assert pe.FILE_HEADER.Machine==0x8664
defs=['LIBRARY dwmapi','EXPORTS']
asm=['.code','extern mProcs:QWORD']
names=[]; ordinals=[]
for i,e in enumerate(symbols):
    name=e.name.decode('ascii') if e.name else None
    defs.append(f'{name or "ordinal"+str(e.ordinal)}=f{i} @{e.ordinal}'+(' NONAME' if name is None else ''))
    asm.extend([f'f{i} proc',f'jmp mProcs[8*{i}]',f'f{i} endp'])
    names.append('"'+name+'"' if name else 'nullptr');ordinals.append(str(e.ordinal))
asm.append('end')
(dest/'dwmapi.def').write_text('\n'.join(defs)+'\n')
(dest/'dwmapi.asm').write_text('\n'.join(asm)+'\n')
(dest/'exports.generated.h').write_text(f'constexpr size_t ExportCount={len(symbols)};\n'+
    'static const char* ExportNames[]={'+','.join(names)+'};\n'+
    'static const WORD ExportOrdinals[]={'+','.join(ordinals)+'};\n')
print(f'Generated {len(symbols)} named/ordinal system DWM exports')
