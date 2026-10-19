"""Verify the native dice victory branch directly from installed scene assets."""
import argparse,json,pathlib,sys,warnings
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'build/silksong-tools/python'))
import UnityPy
warnings.simplefilter('ignore')
UnityPy.config.FALLBACK_UNITY_VERSION='6000.0.50f1'
parser=argparse.ArgumentParser()
parser.add_argument('--game-path',default=r'D:/SteamLibrary/steamapps/common/Hollow Knight Silksong')
args=parser.parse_args()
root=pathlib.Path(args.game_path)/'Hollow Knight Silksong_Data/StreamingAssets/aa/StandaloneWindows64'
paths=list(root.rglob('coral_33.bundle'))
assert len(paths)==1, 'Dice scene changed'
matches=[]
for obj in UnityPy.load(str(paths[0])).objects:
 if obj.type.name!='MonoBehaviour':continue
 if b'Always Win' not in obj.get_raw_data():continue
 t=obj.read_typetree();f=t.get('fsm',{})
 if f.get('name')=='Play Control':matches.append(f)
assert len(matches)==1, 'Native dice game controller changed'
f=matches[0];variables=f['variables']
for kind,name in [('boolVariables','Always Win'),('boolVariables','Hornet Turn'),('intVariables','Wager Amount'),('gameObjectVariables','Dice Pilgrim')]:
 assert any(v['name']==name for v in variables[kind]), name
states={s['name']:s for s in f['states']}
win=states['Who Won?'];a=win['actionData']
starts=a['actionStartIndex']+[len(a['paramName'])]
checks=[]
for index,action in enumerate(a['actionNames']):
 if action!='HutongGames.PlayMaker.Actions.BoolTest' or not a['actionEnabled'][index]:continue
 params={}
 for i in range(starts[index],starts[index+1]):
  name=a['paramName'][i];pos=a['paramDataPos'][i]
  if a['paramDataType'][i]==17:params[name]=a['fsmBoolParams'][pos]['name']
  elif a['paramDataType'][i]==23:params[name]=a['stringParams'][pos]
 checks.append(params)
assert {'boolVariable':'Always Win','isTrue':'HORNET','isFalse':''} in checks, checks
transitions={t['fsmEvent']['name']:t['toState'] for t in win['transitions']}
assert transitions['HORNET']=='Gain Rosaries'
assert transitions['PILGRIM']=='Lose Rosaries'
reward=states['Gain Rosaries']['actionData']
assert 'HutongGames.PlayMaker.Actions.PlayerDataIntAdd' in reward['actionNames']
assert any(v.get('value')=='dicePilgrimBank' for v in reward['fsmStringParams'])
assert any(c['FunctionName']=='AddGeo' and c['IntParameter']['name']=='Wager Amount' for c in reward['functionCallParams'])
print('PASS: exact dice controller, native Always Win -> HORNET -> Gain Rosaries, original bank and AddGeo reward.')
