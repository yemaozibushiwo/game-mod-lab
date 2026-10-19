import sys,pathlib,json,warnings,argparse
ROOT=pathlib.Path(__file__).resolve().parents[2]
parser=argparse.ArgumentParser()
parser.add_argument("--game-path",default=r"D:/SteamLibrary/steamapps/common/Hollow Knight Silksong")
args=parser.parse_args()
sys.path.insert(0,str(ROOT/'build/silksong-tools/python'))
import UnityPy
UnityPy.config.FALLBACK_UNITY_VERSION='6000.0.50f1'
warnings.simplefilter('ignore')
root=pathlib.Path(args.game_path)/'Hollow Knight Silksong_Data/StreamingAssets/aa/StandaloneWindows64'
out=ROOT/'build/silksong/item-info/assets';out.mkdir(parents=True,exist_ok=True)
paths=[*root.glob('herocollections*.bundle'),*root.glob('globalsettings*.bundle'),*root.glob('inventory*.bundle'),*root.glob('herodynamic*.bundle'),*root.glob('herostatic*.bundle'),*root.rglob('collectableitems.bundle'),*root.rglob('herocontrollerconfigs.bundle'),*root.rglob('toolitems.bundle'),*root.rglob('temptools.bundle'),*root.rglob('crestitems.bundle')]
paths += [root.parent.parent.parent/'resources.assets',root/'heroloading_assets_all.bundle',root/'coremanagers_assets__gamemanager.bundle',root/'toolui_assets_all.bundle']
paths += [root/'fsmtemplates_assets_shared.bundle']
paths += list(root.glob('*monoscripts.bundle'))
for name in ['damages.bundle','costs.bundle','profiles.bundle','timers.bundle','damagetags.bundle','materium.bundle','relics.bundle','shopitems.bundle']:
 paths += list(root.rglob(name))
paths += [root/'coremanagers_assets__uimanager.bundle']
paths += [root/'coremanagers_assets__gamecameras.bundle']
paths += [root/'globalpoolprefabs_assets_all.bundle']
paths += [root/'localpoolprefabs_assets_shared.bundle']
for p in paths:
 env=UnityPy.load(str(p)); records=[]
 for o in env.objects:
  if o.type.name not in ('MonoBehaviour','GameObject','MonoScript','Transform','TextAsset'):continue
  try:t=o.read_typetree()
  except Exception:continue
  records.append(dict(id=o.path_id,file=o.assets_file.name,type=o.type.name,data=t))
 (out/(p.name+'.json')).write_text(json.dumps(dict(externals={f.name:[getattr(x,'path','') for x in f.externals] for f in env.assets},objects=records),ensure_ascii=False,default=lambda v:list(v) if isinstance(v,bytes) else str(v)),encoding='utf-8')
 print(p.name,len(records),flush=True)
