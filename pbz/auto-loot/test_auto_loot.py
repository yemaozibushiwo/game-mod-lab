"""Exercise the shipped Lua at its engine boundary; requires lupa."""
from pathlib import Path
from lupa import LuaRuntime

lua = LuaRuntime()
lua.execute('''
function obj(t)
 t=t or {}; t.IsValid=function(self) return not self.invalid end
 t.GetFullName=function(self) return self.name or 'object' end
 t.GetClass=function(self) return {GetFName=function() return {
  ToString=function() return self.class end} end} end
 return t
end
function print() end
function LoopAsync(ms,fn) loop=fn end
function ExecuteInGameThread(fn) fn() end
Key={F8=119}
function RegisterKeyBind() error('always-on auto loot must not register a toggle key') end
calls=0; paused=false; blocked=false; sequence=false
loot=obj{class='BP_Rubbish_C',name='loot1',bDestroyed=false,
 ['Not Interact']=false,['Start Interact']=false}
component=obj{CurrentInteractActor=loot,
 HasValidLevelSequencePlayer=function() return sequence end,
 CanTriggerInteract=function() return not blocked end,
 StartInteract=function() calls=calls+1 end}
pawn=obj{class='BP_Renewal_Hun_C',name='player',PBZInteract=component,
 AttributeSetBase={Health={CurrentValue=100}}}
pc=obj{Pawn=pawn}
package.preload.UEHelpers=function() return {
 GetPlayerController=function() return pc end,
 GetGameplayStatics=function() return {IsGamePaused=function() return paused end} end} end
''')
module = lua.execute((Path(__file__).parent / 'PBZAutoLoot/Scripts/main.lua').read_text())
tick = module['tick']

def run(code, expected):
    lua.execute(code)
    tick()
    assert lua.globals().calls == expected, code

run("loot.class='BP_Chest_C'", 0)
run("loot.class='BP_Rubbish_Subclass_C'", 0)
run("loot.class='BP_Rubbish_C'; paused=true", 0)
run("paused=false; blocked=true", 0)
run("blocked=false; sequence=true", 0)
run("sequence=false; component.InteractingActor=obj{}", 0)
run("component.InteractingActor=nil; component.FadeInteractActor=obj{}", 0)
run("component.FadeInteractActor=nil; pawn.AttributeSetBase.Health.CurrentValue=0", 0)
run("pawn.AttributeSetBase.Health.CurrentValue=100; loot.bDestroyed=true", 0)
run("loot.bDestroyed=false; loot['Not Interact']=true", 0)
run("loot['Not Interact']=false; loot['Start Interact']=true", 0)
run("loot['Start Interact']=false", 1)
for _ in range(100):
    tick()
assert lua.globals().calls == 3, 'retry cap must prevent duplicate request loops'
run('component.CurrentInteractActor=nil', 3)
run("loot.name='loot2'; component.CurrentInteractActor=loot", 4)
run("pawn.PBZInteract={IsValid=function() error('changed interface') end}", 4)
run('pawn.PBZInteract=component', 4)  # error disables further writes
print('PASS: always on without keybinds, allowlist, pause/death/blockers, retry cap, target change, fail-closed')
