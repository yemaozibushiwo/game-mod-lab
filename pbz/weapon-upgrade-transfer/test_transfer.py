"""Run the shipped transaction policy against a stateful native-interface model."""
from pathlib import Path
from lupa import LuaRuntime

ROOT = Path(__file__).parent
lua = LuaRuntime(unpack_returned_tuples=True)
lua.globals().Core = lua.execute((ROOT / 'PBZWeaponUpgradeTransfer/Scripts/TransferCore.lua').read_text())
lua.execute('''
function fixture(oldLevel,newLevel,expensive)
 local s={levels={old=oldLevel,new=newLevel,other=17},items={stone=8,talisman=0},dust=1000,calls=0}
 local function price(id,lv) return {dust=(id=='new' and expensive or 10)*lv,materials={stone=lv}} end
 local api={
  level=function(id) return s.levels[id] end,maxLevel=function() return 30 end,
  dust=function() return s.dust end,count=function(id) return s.items[id] or 0 end,
  price=price,
  reset=function(id,lv)
   local q=Core.quote({price=price},id,lv+1,s.levels[id]);s.levels[id]=lv;s.calls=s.calls+1
   if s.badRefund then q.dust=q.dust+1;s.badRefund=false end
   return q
  end,
  upgrade=function(id,delta) s.levels[id]=s.levels[id]+delta;s.calls=s.calls+1 end,
  changeItem=function(id,delta)
   s.items[id]=(s.items[id] or 0)+delta
   if s.failItem then s.failItem=false;error('injected item failure after write') end
  end,
  changeDust=function(delta)
   if s.dropDust then s.dropDust=false;return end
   s.dust=s.dust+delta
  end,
 }
 return s,api
end
function total(s,api)
 local d,stone=s.dust,s.items.stone
 for _,id in ipairs({'old','new'}) do local q=Core.quote(api,id,2,s.levels[id]);d=d+q.dust;stone=stone+(q.materials.stone or 0) end
 return d,stone
end
local n=0
for a=1,30 do for b=1,30 do
 local s,api=fixture(a,b,10);local d,m=total(s,api)
 local result=Core.transfer(api,'old','new')
 local dd,mm=total(s,api)
 assert(dd==d and mm==m,'resources must be conserved')
 assert(s.levels.other==17 and s.items.talisman==0,'unrelated weapon and token must not change')
 if a>1 then assert(s.levels.old==1 and s.levels.new==math.max(a,b)) else assert(s.calls==0) end
 n=n+1
end end
-- Different weapon prices, insufficient funds, partial upgrade, and native cap.
for _,cost in ipairs({1,9,20,1000}) do
 local s,api=fixture(11,1,cost);local d,m=total(s,api)
 local r=Core.transfer(api,'old','new');local dd,mm=total(s,api)
 assert(d==dd and m==mm and s.dust>=0 and s.items.stone>=0)
 assert(s.levels.new<=11 and s.levels.old==1)
 if cost==1000 then assert(r.partial) end
end
local s,api=fixture(30,1,10);api.maxLevel=function()return 10 end
Core.transfer(api,'old','new');assert(s.levels.new==10)
-- Fail after each kind of mutation: levels, items and money must all roll back.
for _,failure in ipairs({'badRefund','failItem','dropDust'}) do
 local s,api=fixture(11,6,10);s[failure]=true
 local ok,err=pcall(Core.transfer,api,'old','new')
 assert(not ok and tostring(err):find('rollback=true',1,true))
 assert(s.levels.old==11 and s.levels.new==6 and s.items.stone==8 and s.dust==1000)
end
-- Invalid prices stop before mutation.
for _,value in ipairs({-1,0.5,0/0,math.huge}) do
 local s,api=fixture(11,1,10);api.price=function() return {dust=value,materials={stone=1}} end
 assert(not pcall(Core.transfer,api,'old','new'));assert(s.calls==0)
end
-- Swapping equipped slots, drawing a weapon, no-op, removal, and ambiguous multi-replace.
assert(Core.replacement({'A','B'},{'B','A'})==nil)
assert(Core.replacement({'A','B'},{'A','B'})==nil)
assert(Core.replacement({'A','B'},{'A','None'})==nil)
assert(Core.replacement({'A','B'},{'C','D'})==nil)
local a,b=Core.replacement({'A','B'},{'C','B'});assert(a=='A' and b=='C')
-- Regression: either slot can be level 1 after a manual refund. Fund the newly
-- selected weapon from inventory, using the other equipped weapon as the goal.
for slot=1,2 do
 local before=slot==1 and {'old','other'} or {'other','old'}
 local after=slot==1 and {'new','other'} or {'other','new'}
 local old,new=Core.replacement(before,after)
 local s,api=fixture(1,1,10);s.items.stone=100;s.dust=10000
 local d,m=total(s,api)
 local r=Core.transfer(api,old,new,11);local dd,mm=total(s,api)
 assert(r.changed and s.levels.new==11 and s.levels.old==1 and s.levels.other==17)
 assert(d==dd and m==mm and s.calls==1,'no refund call for a level-1 donor')
end
local s,api=fixture(1,6,10);s.items.stone=100;s.dust=10000
Core.transfer(api,'old','new',11);assert(s.levels.new==11,'keep and top up existing upgrades')
local s,api=fixture(1,1,10);s.items.stone=0;s.dust=0
local r=Core.transfer(api,'old','new',11);assert(not r.changed and r.partial and s.calls==0)
local s,api=fixture(1,1,10)
local r=Core.transfer(api,'old','new',11);assert(r.partial and s.levels.new==3 and s.items.stone==3)
local s,api=fixture(6,1,10);s.items.stone=100
Core.transfer(api,'old','new',11);assert(s.levels.new==6,'funded donor retains its own level goal')
local s,api=fixture(1,1,10);s.items.stone=100;s.dust=10000;s.failItem=true
local ok,err=pcall(Core.transfer,api,'old','new',11)
assert(not ok and tostring(err):find('rollback=true',1,true))
assert(s.levels.old==1 and s.levels.new==1 and s.items.stone==100 and s.dust==10000)
print('PASS: '..n..' level pairs; conservation, no talisman, partial/cap, rollback and slot selection')
print('PASS: level-1 donor regression for both slots, top-up, partial/no funds and rollback')
''')
