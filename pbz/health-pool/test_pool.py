"""Exercise the shipped Lua against a small engine boundary mock (requires lupa)."""
from pathlib import Path
from lupa import LuaRuntime

lua = LuaRuntime()
lua.execute(r'''
function obj(t) t=t or {}; t.IsValid=function() return true end; return t end
function name(s) return {ToString=function() return s end} end
function ref(v) return {get=function() return v end} end
function scalar(v) return {Value=v} end
function LoopAsync(ms,fn) loop=fn end
function ExecuteInGameThread(fn) fn() end
function FName(s) return name(s) end
function print(...) end
attrs=obj{Health={BaseValue=100,CurrentValue=100},Health_Max={BaseValue=100,CurrentValue=100}}
tutorial=0
pawn=obj{AttributeSetBase=attrs,GetFullName=function() return 'player1' end,
 AbilitySystemComponent={GetGameplayTagCount=function() return tutorial end},
 ['Health Post Func']=function() end}
-- The November update leaves GM_SetHealth callable but does not change HP.
-- Any accidental dependence on the command must fail the conversion assertions.
pc=obj{Pawn=pawn,CheatManager=obj{GM_SetHealth=function() end}}
package.preload.UEHelpers=function() return {GetPlayerController=function() return pc end} end
info={CurrentTime=3,DisplayTime=3,CurrentLevel=0,
 SetCurrentTime=function(self,n) self.CurrentTime=n end,
 SetDisplayTime=function(self,n) self.DisplayTime=n end}
modifier={Attribute={AttributeName=name('Health')},ModifierOp=0,
 ModifierMagnitude={MagnitudeCalculationType=1,AttributeBasedMagnitude={
 BackingAttribute={AttributeToCapture={AttributeName=name('Health_Max')}},
 AttributeCurve={},Coefficient=scalar(.5),PreMultiplyAdditiveValue=scalar(0),PostMultiplyAdditiveValue=scalar(0)}}}
custom={Attribute={AttributeName=name('Health')},ModifierOp=0,ModifierMagnitude={MagnitudeCalculationType=2,
 CustomMagnitude={Coefficient=scalar(0),PreMultiplyAdditiveValue=scalar(0),PostMultiplyAdditiveValue=scalar(0),
 FinalLookupCurve={},CalculationClassMagnitude=obj{
 GetFullName=function() return 'BlueprintGeneratedClass /PBZCombatAsset/Prototypes/GameplayEffects/Medicine/YaoHuLu/GEC_Medicine_HealthConditionRecover_YaoHuLu.GEC_Medicine_HealthConditionRecover_YaoHuLu_C' end,
 GetCDO=function() return {Healththreshold_Percentage=.2} end}}}}
effect=obj{DurationPolicy=0,Modifiers={ForEach=function(_,fn) fn(1,ref(modifier)); fn(2,ref(custom)) end}}
widget=obj{OriMaxHP=100,HPMaxAttribute=1000,AnimHPBar_1=obj{},GetFullName=function() return 'hud1' end,
 MaxHealthChanged=function(self,n) self.width=(n-self.OriMaxHP)/(self.HPMaxAttribute-self.OriMaxHP) end,
 OnHeathChanged=function(self,n) self.fill=n/attrs.Health_Max.CurrentValue end}
capacity=3
bag=obj{MedicineInfos={ForEach=function(_,fn) fn(ref(name('Hulu')),ref(info)) end},
 GetCurrentMedicineConfig=function(_,id,out) out.GameplayEffect=obj{GetCDO=function() return effect end}; return true end,
 GetMedicineTotalMaxUsage=function() return capacity end}
function FindAllOf(s) if s=='PBZBackPackSubsystem' then return {bag} elseif s=='WB_PlayerHPBar_V1_C' then return {widget} end return {} end
function StaticFindObject(s) return {Conv_ScalableFloatToFloat=function(_,s,l) return s.Value end} end
function eq(a,b) assert(math.abs(a-b)<.001,tostring(a)..' != '..tostring(b)) end
''')
lua.execute(Path(__file__).with_name('PBZHealthPool').joinpath('Scripts/main.lua').read_text())
lua.execute(r'''
loop(); eq(attrs.Health.CurrentValue,250); eq(attrs.Health_Max.CurrentValue,250); eq(info.CurrentTime,0)
eq(attrs.Health_Max.BaseValue,100); eq(widget.OriMaxHP,250); eq(widget.HPMaxAttribute,2500); eq(widget.width,0); eq(widget.fill,1)
for i=1,30 do loop() end; eq(attrs.Health.CurrentValue,250); eq(attrs.Health_Max.CurrentValue,250)
attrs.Health.CurrentValue=180; loop(); eq(attrs.Health.CurrentValue,180)
info.CurrentTime=3; attrs.Health.CurrentValue=250; loop(); eq(attrs.Health_Max.CurrentValue,250); eq(info.CurrentTime,0)
attrs.Health.CurrentValue=0; info.CurrentTime=3; loop(); eq(attrs.Health.CurrentValue,0); eq(info.CurrentTime,3)
attrs.Health.CurrentValue=100; attrs.Health_Max.CurrentValue=100; tutorial=1
loop(); eq(info.CurrentTime,3); eq(attrs.Health_Max.CurrentValue,100)
tutorial=0; loop(); eq(attrs.Health.CurrentValue,250); eq(info.CurrentTime,0)
attrs.Health_Max.CurrentValue=120; attrs.Health.CurrentValue=120; info.CurrentTime=3
loop(); eq(attrs.Health_Max.CurrentValue,300); eq(attrs.Health.CurrentValue,300)
modifier.ModifierMagnitude.AttributeBasedMagnitude.Coefficient.Value=.6
loop(); eq(attrs.Health_Max.CurrentValue,336); eq(attrs.Health.CurrentValue,336)
attrs.Health.CurrentValue=300
capacity=4; info.CurrentTime=1; loop(); eq(attrs.Health_Max.CurrentValue,408); eq(attrs.Health.CurrentValue,372)
modifier.ModifierMagnitude.MagnitudeCalculationType=3; info.CurrentTime=2
loop(); eq(info.CurrentTime,2); eq(attrs.Health.CurrentValue,372)
modifier.ModifierMagnitude.MagnitudeCalculationType=1
info.SetCurrentTime=function() error('simulated setter failure') end
loop(); eq(info.CurrentTime,2); eq(attrs.Health.CurrentValue,372); eq(attrs.Health_Max.CurrentValue,408)
loop(); eq(info.CurrentTime,2); eq(attrs.Health.CurrentValue,372); eq(attrs.Health_Max.CurrentValue,408)
info.SetCurrentTime=function(self,n) self.CurrentTime=n end
info.CurrentTime=0
custom.ModifierMagnitude.CustomMagnitude.Coefficient.Value=.1
loop(); eq(attrs.Health_Max.CurrentValue,456); eq(attrs.Health.CurrentValue,420)
for i=1,30 do loop() end; eq(attrs.Health.CurrentValue,420)
eq(widget.OriMaxHP,380); eq(widget.HPMaxAttribute,3800)
eq(widget.width,(120-100)/(1000-100)); eq(widget.fill,420/456)
-- Recreated/reset HUD must be recalibrated once, without multiplying it twice.
widget.OriMaxHP=100; widget.HPMaxAttribute=1000; loop(); eq(widget.OriMaxHP,380)
loop(); eq(widget.OriMaxHP,380)
-- Equipment appears late on load and the engine clamps HP to its native maximum.
attrs.Health_Max.CurrentValue=126; attrs.Health.CurrentValue=126
loop(); eq(attrs.Health_Max.CurrentValue,478.8); eq(attrs.Health.CurrentValue,442.8)
eq(attrs.Health_Max.BaseValue,100)
for i=1,20 do loop() end; eq(attrs.Health.CurrentValue,442.8)
-- Additional same-frame damage below the native clamp is still kept.
attrs.Health_Max.CurrentValue=120; attrs.Health.CurrentValue=110
loop(); eq(attrs.Health_Max.CurrentValue,456); eq(attrs.Health.CurrentValue,410)
-- Conversion also works before/without a CheatManager being constructed.
pc.CheatManager=nil
attrs.Health.CurrentValue=200; info.CurrentTime=1
loop(); eq(attrs.Health.CurrentValue,284); eq(attrs.Health.BaseValue,284); eq(info.CurrentTime,0)
for i=1,20 do loop() end; eq(attrs.Health.CurrentValue,284)
''')
print('PASS: conversion, damage, refill, death, tutorial, stat rebuild, upgraded normal/conditional heal, capacity, rollback, HUD density/reset')
