"""Patch a current-game DSLuaDecompiler output; never ship a replacement from an older game."""
import argparse
import hashlib
import json
import re
from pathlib import Path

RAW_SHA256 = 'bb8e5e9df8e73182c029c507fb0a01c2f9ac8f31ab9e5c26675ab5084927cdca'
HELPER = '''-- PlayerAirJump 0.2.0: sample the native button duration before action filtering.
PlayerAirJumpHeld = false
PlayerAirJumpRequested = false
PlayerAirJumpAirTime = 0
PlayerAirJumpLogReady = false

function PlayerAirJumpLog(message)
    pcall(function()
        local file = io.open("D:/SteamLibrary/steamapps/common/ELDEN RING/Game/PlayerAirJump.log", "a")
        if file then
            file:write(message .. "\\n")
            file:close()
        end
    end)
end

function PlayerAirJumpInput()
    local pressed = env(1108, 6) > 0
    local fresh = pressed and not PlayerAirJumpHeld
    PlayerAirJumpHeld = pressed
    PlayerAirJumpRequested = false
    if env(1007) == TRUE or env(500) == TRUE or env(555) == TRUE or env(504) == TRUE then
        PlayerAirJumpAirTime = 0
        return
    end
    if not PlayerAirJumpLogReady then
        PlayerAirJumpLogReady = true
        PlayerAirJumpLog("PlayerAirJump 0.2.0 loaded")
    end
    if env(1000) <= 0 or env(201) == TRUE or env(248) == TRUE then
        PlayerAirJumpAirTime = 0
        return
    end
    PlayerAirJumpAirTime = PlayerAirJumpAirTime + GetDeltaTime()
    if fresh and PlayerAirJumpAirTime >= 0.1 then
        PlayerAirJumpRequested = true
        PlayerAirJumpLog("air input; request=" .. tostring(env(1106, 6)))
    end
end

function PlayerAirJump()
    if not PlayerAirJumpRequested then
        return FALSE
    end
    PlayerAirJumpRequested = false
    if env(1007) == TRUE or env(500) == TRUE or env(555) == TRUE or env(504) == TRUE then
        return FALSE
    end
    if env(1000) <= 0 or env(201) == TRUE or env(248) == TRUE then
        return FALSE
    end
    local result = ExecPlayerAirJump()
    if result == TRUE then
        PlayerAirJumpAirTime = 0
        PlayerAirJumpLog("native air jump dispatched")
    end
    return result
end

'''
ACT_ADDITION = '''    if PlayerAirJump() == TRUE then
        return TRUE
    end
'''
FALL_ADDITION = '''    if fall_style == FALL_DEFAULT and PlayerAirJump() == TRUE then
        return TRUE
    end
'''
UPDATE_ADDITION = '    PlayerAirJumpInput()\n'

def block(source, name):
    match = re.search(r'^function ' + re.escape(name) + r'\([^\n]*\)\n', source, re.M)
    assert match, name
    end = source.index('\nend\n', match.end()) + len('\nend\n')
    return match.start(), end, source[match.start():end]

def patch(source):
    assert 'PlayerAirJump' not in source
    _, _, native_jump = block(source, 'ExecJump')
    input_guard = '    if env(1106, ACTION_ARM_CHANGE_STYLE) == FALSE and env(700) == FALSE then\n        return FALSE\n    end\n'
    assert native_jump.count(input_guard) == 1
    # All jump mechanics stay native; only the ground-only request check is omitted.
    air_jump = native_jump.replace('function ExecJump()', 'function ExecPlayerAirJump()', 1).replace(input_guard, '', 1)
    helper = HELPER + air_jump + '\n'
    start, end, old = block(source, 'Act_Jump')
    anchor = '    if ExecDamage(FALSE, FALSE) == TRUE then\n        return TRUE\n    end\n'
    assert old.count(anchor) == 1
    changed = old.replace(anchor, anchor + ACT_ADDITION)
    result = source[:start] + helper + changed + source[end:]
    start, end, oldfall = block(result, 'FallCommonFunction')
    anchor = '    act(147)\n'
    assert oldfall.count(anchor) == 1
    changedfall = oldfall.replace(anchor, anchor + FALL_ADDITION)
    result = result[:start] + changedfall + result[end:]
    start, end, update = block(result, 'Update')
    anchor = '    SetStyleSpecialEffect()\n'
    assert update.count(anchor) == 1
    result = result[:start] + update.replace(anchor, anchor + UPDATE_ADDITION) + result[end:]
    # Exact inverse proves every original character outside the two insertions is preserved.
    assert result.replace(helper, '', 1).replace(ACT_ADDITION, '', 1).replace(FALL_ADDITION, '', 1).replace(UPDATE_ADDITION, '', 1) == source
    return result

if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--raw', required=True)
    ap.add_argument('--decompiled', required=True)
    ap.add_argument('--output', required=True)
    args = ap.parse_args()
    assert hashlib.sha256(Path(args.raw).read_bytes()).hexdigest() == RAW_SHA256, 'Unsupported original HKS'
    source = Path(args.decompiled).read_text(encoding='utf-8-sig')
    result = patch(source)
    out = Path(args.output); out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(result.encode('utf8'))
    report = dict(version='0.2.0', gameVersion='1.17.1', originalHksSha256=RAW_SHA256,
                  decompiledSha256=hashlib.sha256(source.encode()).hexdigest(),
                  outputSha256=hashlib.sha256(out.read_bytes()).hexdigest(),
                  patchedFunctions=['Update', 'Act_Jump', 'FallCommonFunction'],
                  inputSource='native ActionDuration (1108), release/press edge',
                  realGameValidation='pending; 0.1.0 failed user test',
                  nativeJumpActionPreserved=True, horseFunctionsUnchanged=True,
                  otherOriginalSourceUnchanged=True)
    (out.parents[2] / 'verification.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
    print(json.dumps(report))
