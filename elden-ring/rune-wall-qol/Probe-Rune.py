"""Inspect the supported running game; optional one-byte activation probe."""
import argparse
import ctypes as c
import json
import struct
import time
from ctypes import wintypes as w

parser=argparse.ArgumentParser()
parser.add_argument('--pid',required=True,type=int)
parser.add_argument('--activate',action='store_true')
args=parser.parse_args()
k=c.WinDLL('kernel32',use_last_error=True)
k.OpenProcess.argtypes=[w.DWORD,w.BOOL,w.DWORD]; k.OpenProcess.restype=w.HANDLE
k.ReadProcessMemory.argtypes=[w.HANDLE,c.c_void_p,c.c_void_p,c.c_size_t,c.POINTER(c.c_size_t)]
k.WriteProcessMemory.argtypes=k.ReadProcessMemory.argtypes
k.CloseHandle.argtypes=[w.HANDLE]
h=k.OpenProcess(0x410 | (0x28 if args.activate else 0),False,args.pid)
if not h: raise c.WinError(c.get_last_error())
class MODULEENTRY32W(c.Structure):
    _fields_=[('dwSize',w.DWORD),('th32ModuleID',w.DWORD),('th32ProcessID',w.DWORD),('GlblcntUsage',w.DWORD),('ProccntUsage',w.DWORD),('modBaseAddr',c.c_void_p),('modBaseSize',w.DWORD),('hModule',w.HMODULE),('szModule',w.WCHAR*256),('szExePath',w.WCHAR*260)]
k.CreateToolhelp32Snapshot.argtypes=[w.DWORD,w.DWORD]; k.CreateToolhelp32Snapshot.restype=w.HANDLE
k.Module32FirstW.argtypes=[w.HANDLE,c.POINTER(MODULEENTRY32W)]
s=k.CreateToolhelp32Snapshot(0x18,args.pid); m=MODULEENTRY32W(); m.dwSize=c.sizeof(m)
assert k.Module32FirstW(s,c.byref(m))
assert m.szModule.lower()=='eldenring.exe'
base=m.modBaseAddr; k.CloseHandle(s)
def read(p,n):
    b=c.create_string_buffer(n); size=c.c_size_t()
    if not k.ReadProcessMemory(h,p,b,n,c.byref(size)) or size.value!=n: raise c.WinError(c.get_last_error())
    return b.raw
def u32(p): return struct.unpack('<I',read(p,4))[0]
def ptr(p): return struct.unpack('<Q',read(p,8))[0]
nt=base+u32(base+0x3c)
assert u32(nt+8)==0x6A96B418 and u32(nt+0x50)==0x05E0DA00
pg=ptr(ptr(base+0x3D61F98)+8)
world=ptr(base+0x3D69FF8); player=ptr(ptr(world+0x10EF8))
assert player and pg and 1<=u32(pg+0x68)<=713
assert ptr(player+0x580)==pg
def snapshot():
    effect=ptr(player+0x178)
    node=ptr(effect+8) if effect else 0
    effects=[]; visited=set()
    while node and node not in visited and len(effects)<256:
        visited.add(node); effects.append(u32(node+8)); node=ptr(node+0x30)
    return dict(level=u32(pg+0x68),hp=u32(pg+0x10),max_hp=u32(pg+0x14),rune_handle=hex(u32(pg+0x5c0)),rune_arc_active=read(pg+0xff,1)[0],active_rune_effects=[e for e in effects if 600<=e<=699],base_stats=list(struct.unpack('<8I',read(pg+0x3c,32))),effective_stats=list(struct.unpack('<9I',read(pg+0x288,36))))
before=snapshot(); print(json.dumps({'before':before},ensure_ascii=False))
if args.activate:
    rune=u32(pg+0x5c0)
    assert ((rune>>28)&7)==3 and 191<=(rune&0xffffff)<=196
    assert before['rune_arc_active']==0
    assert ptr(ptr(base+0x3D61F98)+8)==pg
    value=c.c_ubyte(1); size=c.c_size_t()
    assert k.WriteProcessMemory(h,pg+0xff,c.byref(value),1,c.byref(size)) and size.value==1
    time.sleep(1)
    print(json.dumps({'after':snapshot()},ensure_ascii=False))
k.CloseHandle(h)
