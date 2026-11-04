-- PBZ CL-301524_JKS-17219 / UE4SS 1195.
-- Only press the native interaction path for a currently selected ground pickup.
local UE = require('UEHelpers')
local enabled, queued, failed = true, false, false
local targetKey, attempts, cooldown = '', 0, 0
local function log(s) print('[PBZAutoLoot] '..s..'\n') end
local function valid(o) return o ~= nil and o:IsValid() end
local function tick()
    if not enabled or failed then return end
    local pc = UE.GetPlayerController()
    if not valid(pc) or not valid(pc.Pawn) then return end
    local p = pc.Pawn
    if p:GetClass():GetFName():ToString() ~= 'BP_Renewal_Hun_C' then return end
    if p.AttributeSetBase.Health.CurrentValue <= 0 then return end
    local gs = UE.GetGameplayStatics()
    if gs:IsGamePaused(p) then return end
    local c = p.PBZInteract
    if not valid(c) or valid(c.InteractingActor) or valid(c.FadeInteractActor) then return end
    if c:HasValidLevelSequencePlayer() then return end
    local a = c.CurrentInteractActor
    if not valid(a) then targetKey=''; attempts=0; cooldown=0; return end
    -- Exact allowlist: never target a chest, NPC, switch, or an unknown subclass.
    if a:GetClass():GetFName():ToString() ~= 'BP_Rubbish_C' then return end
    if a.bDestroyed or a['Not Interact'] or a['Start Interact'] then return end
    if c:CanTriggerInteract(a) ~= true then return end
    local key = p:GetFullName()..'|'..a:GetFullName()
    if key ~= targetKey then targetKey=key; attempts=0; cooldown=0 end
    if cooldown > 0 then cooldown=cooldown-1; return end
    if attempts >= 3 then return end
    attempts=attempts+1; cooldown=8
    -- No inventory writes, direct Pickup calls, target overrides or actor deletion.
    c:StartInteract()
    log('Native pickup requested: '..a:GetFullName())
end
local function safeTick()
    local ok,err=pcall(tick)
    if not ok then failed=true; log('Stopped after interface error: '..tostring(err)) end
end
LoopAsync(250,function()
    if failed then return true end
    if queued then return end
    queued=true
    ExecuteInGameThread(function() queued=false; safeTick() end)
end)
RegisterKeyBind(Key.F8,function()
    ExecuteInGameThread(function()
        enabled=not enabled
        log(enabled and 'ON' or 'OFF')
    end)
end)
log('0.1.0 loaded; ground pickups only; F8 toggles automatic interaction.')
return {tick=safeTick}
