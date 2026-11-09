-- PBZ CL-302256_JKS-17280 / UE4SS 1217.
-- Only press the native interaction path for a currently selected ground pickup.
local UE = require('UEHelpers')
local queued, failed = false, false
local targetKey, attempts, cooldown = '', 0, 0
local function log(s) print('[PBZAutoLoot] '..s..'\n') end
local function valid(o) return o ~= nil and o:IsValid() end
local function isPickup(a)
    local class = a:GetClass()
    local name = class:GetFName():ToString()
    if name == 'BP_Rubbish_C' then return true end
    -- The game uses these two named variants for ground pickups. Verify their
    -- parent chain at runtime; do not auto-interact with unknown subclasses.
    if name ~= 'BP_Rubbish_A_C' and name ~= 'BP_Rubbish_b_C' then return false end
    for _ = 1, 32 do
        class = class:GetSuperStruct()
        if not valid(class) then return false end
        if class:GetFName():ToString() == 'BP_Rubbish_C' then return true end
    end
    return false
end
local function tick()
    if failed then return end
    local pc = UE.GetPlayerController()
    if not valid(pc) or not valid(pc.Pawn) then return end
    local p = pc.Pawn
    if p:GetClass():GetFName():ToString() ~= 'BP_Renewal_Hun_C' then return end
    -- A pawn can exist before its attributes are ready during a map transition.
    local attributes = p.AttributeSetBase
    if not valid(attributes) then return end
    local health = attributes.Health.CurrentValue
    if type(health) ~= 'number' or health <= 0 then return end
    local gs = UE.GetGameplayStatics()
    if gs:IsGamePaused(p) then return end
    local c = p.PBZInteract
    if not valid(c) or valid(c.InteractingActor) or valid(c.FadeInteractActor) then return end
    if c:HasValidLevelSequencePlayer() then return end
    local a = c.CurrentInteractActor
    if not valid(a) then targetKey=''; attempts=0; cooldown=0; return end
    -- Track every selected actor, including non-pickups. Otherwise returning to
    -- the same pickup after selecting a chest can leave its retry cap in force.
    local key = p:GetFullName()..'|'..a:GetFullName()
    if key ~= targetKey then targetKey=key; attempts=0; cooldown=0 end
    -- Never target a chest, NPC, switch, or an unknown subclass.
    if not isPickup(a) then return end
    if a.bDestroyed or a['Not Interact'] or a['Start Interact'] then return end
    if c:CanTriggerInteract(a) ~= true then return end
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
log('0.1.3 loaded; always on; ground pickups and known variants; no toggle key.')
return {tick=safeTick}
