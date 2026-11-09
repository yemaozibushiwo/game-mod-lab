"""Verify that the patch owns the colour and rejects other releases."""
from pathlib import Path
import importlib.util
import subprocess
import sys
import tempfile

HERE=Path(__file__).parent
spec=importlib.util.spec_from_file_location('menu_patch',HERE/'patch.py')
module=importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
stock=Path(sys.argv[1]) if len(sys.argv)>1 else Path(r'D:\SteamLibrary\steamapps\common\PBZ\ProjectPBZ\Content\JavaScript\PBZModsMenu\Mods\PBZModsMenu\main.js')
original=stock.read_bytes()
patched=module.patch(original)
assert patched.count(b'const sourceLight = r.DefaultColor;')==1
assert module.OLD.encode() not in patched
try:
    module.patch(original+b'\n')
    raise AssertionError('must reject any differing version')
except ValueError:
    pass
with tempfile.TemporaryDirectory() as tmp:
    file=Path(tmp)/'main.js';file.write_bytes(patched)
    subprocess.run(['node','--check',str(file)],check=True)
    js='''
const assert=require('assert');
let alive=true;
const original={R:0.2,G:0.4,B:0.6,A:0.8};
const borrowed=new Proxy({SpecifiedColor:original,ColorUseRule:2},{get(t,k){if(!alive)throw Error('probe freed');return t[k]}});
const r={DefaultColor:borrowed};let row={},header={},slider={},S={};
const UE={LinearColor:class {constructor(R,G,B,A){Object.assign(this,{R,G,B,A})}},
 SlateColor:class {constructor(color,rule){this.SpecifiedColor=color;this.ColorUseRule=rule}}};
''' + module.NEW + '''
alive=false; original.R=1;
assert.equal(S.classes.light.SpecifiedColor.R,0.2);
assert.equal(S.classes.light.SpecifiedColor.G,0.4);
assert.equal(S.classes.light.ColorUseRule,2);
assert.throws(()=>r.DefaultColor.ColorUseRule,/probe freed/);
console.log('PASS: header colour survives probe destruction and is a value copy');
'''
    subprocess.run(['node','-e',js],check=True)
print('PASS: exact 0.5.1 hash preflight, syntax, owned value, and unknown-version rejection')
