"""Read-only native ABI check of the built DWM forwarding proxy, outside PBZ."""
import ctypes
import struct
import sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'build/pbz-research/debug-python'))
import pefile
system=Path(r'C:\Windows\System32\dwmapi.dll')
proxy=ROOT/'build/pbz-delayed-loader/dwmapi.dll'
expected={(s.ordinal,s.name) for s in pefile.PE(str(system)).DIRECTORY_ENTRY_EXPORT.symbols}
actual={(s.ordinal,s.name) for s in pefile.PE(str(proxy)).DIRECTORY_ENTRY_EXPORT.symbols}
assert expected==actual,(expected-actual,actual-expected)
native=ctypes.WinDLL(str(system));forwarder=ctypes.WinDLL(str(proxy))
get=ctypes.windll.kernel32.GetProcAddress
get.argtypes=[ctypes.c_void_p,ctypes.c_void_p];get.restype=ctypes.c_void_p
for ordinal,name in expected:
    lookup=ctypes.cast(ctypes.c_char_p(name),ctypes.c_void_p) if name else ctypes.c_void_p(ordinal)
    address=get(forwarder._handle,lookup)
    assert address
    opcode=ctypes.string_at(address,6)
    assert opcode[:2]==b'\xff\x25'
    target=ctypes.c_void_p.from_address(address+6+struct.unpack('<i',opcode[2:])[0]).value
    assert target==get(native._handle,lookup),(ordinal,name)
for dll in (native,forwarder):
    result=ctypes.c_int()
    assert dll.DwmIsCompositionEnabled(ctypes.byref(result))==0
    assert result.value==1
print(f'PASS: {len(expected)} named/ordinal exports, all forwarding targets, native DWM call')
