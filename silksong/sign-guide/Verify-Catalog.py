import json,pathlib,sys
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'build/silksong-tools/python'))
from PIL import Image,ImageFont
p=pathlib.Path(__file__).resolve().parent
rows=json.loads((p/'catalog.json').read_text(encoding='utf-8'))
assert len(rows)==20 and len({r['id'] for r in rows})==20
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',22)
titlefont=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',27)
for r in rows:
 with Image.open(p/'Images'/(r['id']+'.png')) as im:
  assert im.width>0 and im.height>0
 line='';count=1
 for c in r['description']:
  if font.getlength(line+c)>425: count+=1;line=c
  else:line+=c
 assert count*28<=137, (r['id'],count)
 assert titlefont.getlength(r['title'])<=430
assert rows[0]['asset']=='song_city_break_sign_pins_workshop'
print('PASS: 20 distinct signs, matching images; body fits 425x137 at 22px; screenshot sign first.')
