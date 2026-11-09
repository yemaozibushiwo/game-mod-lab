-- PBZ CL-302256_JKS-17280, UE4SS 1195. Runtime-only gourd health pool.
local UE = require('UEHelpers')
local state, queued, stopped = nil, false, false
local lastError, lastStatus = '', ''
local hud = {}
local function log(s) print('[PBZHealthPool] '..s..'\n') end
local function valid(o) return o ~= nil and o:IsValid() end
local function near(a,b) return math.abs(a-b)<0.05 end
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<10000000 end

local function syncHud(base,maxHp,hp,oldHp,force)
    local density=maxHp/base
    for _,w in ipairs(FindAllOf('WB_PlayerHPBar_V1_C') or {}) do
        if valid(w) and valid(w.AnimHPBar_1) and w.OriMaxHP>0 then
            local key=w:GetFullName()
            local h=hud[key]
            if not h then
                h={origin=w.OriMaxHP,ceiling=w.HPMaxAttribute}
                hud[key]=h
            else
                -- A native HUD reconstruction can reset either calibration field.
                if h.appliedOrigin and not near(w.OriMaxHP,h.appliedOrigin) then h.origin=w.OriMaxHP end
                if h.appliedCeiling and not near(w.HPMaxAttribute,h.appliedCeiling) then h.ceiling=w.HPMaxAttribute end
            end
            local origin,ceiling=h.origin*density,h.ceiling*density
            local changed=not near(w.OriMaxHP,origin) or not near(w.HPMaxAttribute,ceiling)
            w.OriMaxHP=origin; w.HPMaxAttribute=ceiling
            h.appliedOrigin=origin; h.appliedCeiling=ceiling
            if changed or force then
                -- Scale only the HUD's HP-to-length calibration. The native health
                -- callbacks retain real HP, damage animation, padding and low-HP FX.
                w:MaxHealthChanged(maxHp,maxHp)
                w:OnHeathChanged(hp,oldHp)
            end
        end
    end
end

local function refresh(p,hp,oldHp,maxHp,base)
    syncHud(base,maxHp,hp,oldHp,true)
    p['Health Post Func'](p,hp,oldHp)
    for _,w in ipairs(FindAllOf('WB_quickslot_C') or {}) do
        if valid(w) then w:UpdateNum() end
    end
end

local function findGourd()
    local found
    for _,b in ipairs(FindAllOf('PBZBackPackSubsystem') or {}) do
        if valid(b) then
            b.MedicineInfos:ForEach(function(k,v)
                if k:get():ToString()=='Hulu' then found={bag=b,id=k:get(),info=v:get()} end
            end)
        end
    end
    return found
end

local function healAmount(g,base)
    local out,level = {},{}
    assert(g.bag:GetCurrentMedicineConfig(g.id,out,level), 'medicine config unavailable')
    -- The player/backpack can exist before their soft-referenced effects finish loading.
    if not valid(out.GameplayEffect) then return nil end
    local effect=out.GameplayEffect:GetCDO()
    assert(valid(effect) and effect.DurationPolicy==0, 'unsupported non-instant gourd')
    local lib=StaticFindObject('/Script/GameplayAbilities.Default__AbilitySystemBlueprintLibrary')
    local function scalar(s)
        return lib:Conv_ScalableFloatToFloat(s,g.info.CurrentLevel)
    end
    local heal=0
    effect.Modifiers:ForEach(function(_,r)
        local m=r:get()
        if m.Attribute.AttributeName:ToString()~='Health' then return end
        assert(m.ModifierOp==0,'unsupported health operation')
        local mag=m.ModifierMagnitude
        if mag.MagnitudeCalculationType==0 then
            heal=heal+scalar(mag.ScalableFloatMagnitude)
        elseif mag.MagnitudeCalculationType==1 then
            local a=mag.AttributeBasedMagnitude
            assert(a.BackingAttribute.AttributeToCapture.AttributeName:ToString()=='Health_Max',
                'unsupported healing attribute')
            assert(not valid(a.AttributeCurve.CurveTable),'unsupported attribute curve')
            heal=heal+scalar(a.Coefficient)*(base+scalar(a.PreMultiplyAdditiveValue))
                +scalar(a.PostMultiplyAdditiveValue)
        elseif mag.MagnitudeCalculationType==2 then
            local c=mag.CustomMagnitude
            local cls=c.CalculationClassMagnitude
            assert(valid(cls) and cls:GetFullName()==
                'BlueprintGeneratedClass /PBZCombatAsset/Prototypes/GameplayEffects/Medicine/YaoHuLu/GEC_Medicine_HealthConditionRecover_YaoHuLu.GEC_Medicine_HealthConditionRecover_YaoHuLu_C',
                'unsupported custom healing calculation')
            local threshold=cls:GetCDO().Healththreshold_Percentage
            assert(finite(threshold) and threshold>0 and threshold<1,'invalid conditional threshold')
            assert(not valid(c.FinalLookupCurve.CurveTable),'unsupported custom lookup curve')
            -- Native tests at every level 0..6 confirm this calculation returns
            -- Health_Max below the threshold, zero otherwise. Fold the full usable
            -- bonus into each bottle up front, preserving the low-HP upgrade benefit.
            heal=heal+scalar(c.Coefficient)*(base+scalar(c.PreMultiplyAdditiveValue))
                +scalar(c.PostMultiplyAdditiveValue)
        else error('unsupported healing calculation') end
    end)
    assert(finite(heal) and heal>0 and heal<=base*5,'invalid healing amount')
    return heal
end

local function tick()
    if stopped then return end
    local pc=UE.GetPlayerController()
    if not valid(pc) or not valid(pc.Pawn) then return end
    local p=pc.Pawn
    local a=p.AttributeSetBase
    if not valid(a) then return end
    local hp,maxHp=a.Health.CurrentValue,a.Health_Max.CurrentValue
    if not finite(hp) or not finite(maxHp) or hp<=0 or maxHp<=0 then return end
    local tutorial=p.AbilitySystemComponent:GetGameplayTagCount({TagName=FName('CharacterState.UI.TutorialForcePotion')})
    if tutorial>0 then return end
    local g=findGourd()
    if not g then return end
    local key=p:GetFullName()
    local nativeRebuild=false
    if not state or state.key~=key then
        state={key=key,base=maxHp,target=maxHp}
        log(string.format('Player ready: HP %.3f/%.3f, gourd %d',hp,maxHp,g.info.CurrentTime))
    elseif not near(maxHp,state.target) then
        -- A native stat rebuild replaces our direct runtime maximum with its own value.
        -- Never treat the previous expanded maximum as the next base.
        state.base=maxHp
        nativeRebuild=true
        log(string.format('Native maximum changed: %.3f',maxHp))
    end
    local count=g.info.CurrentTime
    local capacity=g.bag:GetMedicineTotalMaxUsage(g.id)
    assert(type(capacity)=='number' and capacity>=0 and capacity<=100,'invalid gourd capacity')
    -- Save charges can load before the accessory/extra-use capacity contribution.
    if capacity<count then return end
    assert(count>=0 and count%1==0,'invalid gourd charges')
    local heal=healAmount(g,state.base)
    if not heal then return end
    local target=state.base+capacity*heal
    local upgradeCredit=0
    local creditedCharges=0
    if state.heal and (not near(heal,state.heal) or capacity~=state.capacity) then
        -- Revalue the already-converted capacity once. Preserve damage rather than
        -- refilling the pool. Newly granted bottles are part of the capacity delta,
        -- so don't credit them both as an upgrade and as fresh consumables.
        upgradeCredit=capacity*heal-state.capacity*state.heal
        creditedCharges=math.min(count,math.max(0,capacity-state.capacity))
    end
    local targetHp=math.min(target,math.max(1,hp+upgradeCredit+(count-creditedCharges)*heal))
    if nativeRebuild and state.lastHp then
        -- Native equipment initialization/rebuild may clamp HP to its original max.
        -- Recover the converted pool while preserving prior missing HP; any further
        -- drop below the native clamp is real damage, and must also be retained.
        local missing=math.max(0,state.target-state.lastHp)
        local extraDamage=math.max(0,math.min(maxHp,state.lastHp)-hp)
        targetHp=math.min(target,math.max(1,target-missing-extraDamage+count*heal))
    end
    if not near(maxHp,target) or count>0 then
        -- All schema/calculation validation precedes any charge mutation.
        local oldMaxBase,oldHpBase,oldDisplay=a.Health_Max.BaseValue,a.Health.BaseValue,g.info.DisplayTime
        local ok,err=pcall(function()
            -- Leave GAS's native BaseValue untouched (equipment multipliers use it
            -- when rebuilding stats). Only the runtime CurrentValue is expanded.
            a.Health_Max.CurrentValue=target
            -- GM_SetHealth is a silent no-op in CL-302256. Write both health
            -- values; keep the native maximum BaseValue for equipment rebuilds.
            a.Health.BaseValue=targetHp
            a.Health.CurrentValue=targetHp
            assert(near(a.Health.BaseValue,targetHp) and near(a.Health.CurrentValue,targetHp)
                and near(a.Health_Max.CurrentValue,target),'health attribute write rejected target')
            if count>0 then
                g.info:SetCurrentTime(0)
                g.info:SetDisplayTime(0)
                assert(g.info.CurrentTime==0 and g.info.DisplayTime==0,'gourd setter rejected zero')
            end
        end)
        if not ok then
            a.Health_Max.BaseValue=oldMaxBase; a.Health_Max.CurrentValue=maxHp
            a.Health.BaseValue=oldHpBase; a.Health.CurrentValue=hp
            g.info.CurrentTime=count; g.info.DisplayTime=oldDisplay
            error(err)
        end
        state.target=target
        refresh(p,targetHp,hp,target,state.base)
        log(string.format('Converted %d x %.3f: HP %.3f -> %.3f / %.3f; base %.3f; gourd %d',
            count,heal,hp,targetHp,target,state.base,g.info.CurrentTime))
    end
    state.heal=heal; state.capacity=capacity
    state.lastHp=a.Health.CurrentValue
    syncHud(state.base,target,a.Health.CurrentValue,a.Health.CurrentValue,false)
    local status=string.format('HP %.3f/%.3f, gourd %d',a.Health.CurrentValue,a.Health_Max.CurrentValue,g.info.CurrentTime)
    if status~=lastStatus then lastStatus=status; log(status) end
end

local function safeTick()
    local ok,e=pcall(tick)
    if not ok and tostring(e)~=lastError then lastError=tostring(e); log('ERROR: '..lastError) end
end
LoopAsync(250,function()
    if stopped then return true end
    if queued then return end
    queued=true
    ExecuteInGameThread(function() queued=false; safeTick() end)
end)
log('0.2.1 loaded; direct health attributes, all gourd levels and native-length dense HP bar.')
-- Development verification can stop this instance before restarting the game.
return {stop=function() stopped=true end, tick=safeTick}
