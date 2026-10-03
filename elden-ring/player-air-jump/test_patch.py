"""Lua 5.1 checks using native ExecJump from the freshly decompiled game script."""
import sys
from pathlib import Path
from build_patch import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'build/player-air-jump/python-deps'))
from lupa.lua51 import LuaRuntime

source = (ROOT / 'build/player-air-jump/c0000-current.lua').read_text(encoding='utf-8-sig')
common = (ROOT / 'build/player-air-jump/common_define.lua').read_text(encoding='utf-8-sig')
result = patch(source)
lua = LuaRuntime(unpack_returned_tuples=True)
lua.compile(result)
lua.execute('function env(...) return 0 end; function act(...) end; function GetVariable(...) return 0 end; function SetVariable(...) end')
lua.execute(common)
lua.execute(result)
lua.execute('''
testValues = {}; testVars = {}; testEvents = {}; testPress = 0; testDuration = 0
function env(id, arg)
    if id == 1106 then
        if arg == 6 then return testPress else return 0 end
    end
    if id == 1108 then return testDuration end
    if id == 333 then return 16.667 end
    if testValues[id] ~= nil then return testValues[id] end
    if id == 1000 or id == 1001 then return 100 end
    return 0
end
function act(id, ...)
    if id == 9101 then testPress = 0 end
end
function GetVariable(name) return testVars[name] or 0 end
function SetVariable(name, value) testVars[name] = value end
function hkbFireEvent(name) table.insert(testEvents, name) end
function IsLandDead(height) return FALSE end
function ExecDamage(a,b) return FALSE end
function resetTest()
    testValues = {}; testVars = {}; testEvents = {}; testPress = 0; testDuration = 0
    PlayerAirJumpHeld = false; PlayerAirJumpRequested = false; PlayerAirJumpAirTime = 0
end
function PlayerAirJumpLog(message) end
''')
g = lua.globals()
checks = 0
def reset():
    g.resetTest()
def sample(duration=0, frames=8):
    g.testDuration = duration
    for _ in range(frames):
        g.PlayerAirJumpInput()
def press():
    sample(0)
    sample(1, 1)
def assert_no_jump():
    global checks
    assert g.PlayerAirJump() == 0
    assert len(g.testEvents) == 0
    checks += 1

reset(); assert_no_jump()
for blocked in [1007, 500, 555, 201, 248]:
    reset(); g.testValues[blocked] = 1; press(); assert_no_jump()
for depleted in [1000, 1001]:
    reset(); g.testValues[depleted] = 0; press(); assert_no_jump()

# Reproduce the reported failure: air input duration is nonzero, but request stays masked.
# A fresh press works even with ActionRequest false; holding cannot repeat it.
reset()
for _ in range(100):
    press()
    assert g.testPress == 0
    assert g.Act_Jump() == 1
    assert g.testPress == 0
    prior = len(g.testEvents)
    sample(1, 20)
    assert g.Act_Jump() is None
    assert len(g.testEvents) == prior
assert list(g.testEvents.values()) == ['W_Jump_N'] * 100
checks += 1

# Ordinary airborne fall can transition to native jump, too.
reset(); press()
assert g.FallCommonFunction(g.TRUE, g.FALSE, g.FALL_DEFAULT) == 1
assert list(g.testEvents.values()) == ['W_Jump_N']
checks += 1
for style in [g.FALL_LADDER, g.FALL_FACEUP, g.FALL_FACEDOWN]:
    reset(); press()
    g.FallCommonFunction(g.TRUE, g.FALSE, style)
    assert not any(str(e).startswith('W_Jump_') for e in g.testEvents.values())
    checks += 1

# Native damage/death handling wins over an air-jump request.
reset(); press(); g.testValues[202] = g.DAMAGE_TYPE_DEATH_FALLING
assert g.Act_Jump() == 1
assert list(g.testEvents.values()) == ['W_FallDeath']
checks += 1
reset(); press()
lua.execute('function ExecDamage(a,b) return TRUE end')
assert g.Act_Jump() == 1
assert len(g.testEvents) == 0
checks += 1

# A ground jump held into the air cannot accidentally generate another jump.
reset(); g.testValues[201] = 1; sample(1, 1)
g.testValues[201] = 0; sample(1, 30); assert_no_jump()
press(); assert g.PlayerAirJump() == 1; checks += 1

# Mount summoning and premature presses cannot be queued for a later animation.
reset(); g.testValues[504] = 1; press(); assert_no_jump()
reset(); sample(1, 1); assert_no_jump()
sample(1, 30); assert_no_jump()

# Non-jump handlers discard unused requests at the next global update.
reset(); press(); assert g.PlayerAirJumpRequested is True
sample(1, 1); assert_no_jump()

# Original ground input validation stays intact.
reset(); assert g.ExecJump() == 0
g.testPress = 1; assert g.ExecJump() == 1; checks += 1

print(f'{checks} Lua 5.1 behavior checks passed; full script syntax and initialization passed.')
