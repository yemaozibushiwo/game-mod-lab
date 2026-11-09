-- PBZ Steam build 26367565 / CL-302256_JKS-17280, UE4SS 1195.
local UE=require('UEHelpers')
local Core=require('TransferCore')
local M={}
local stopped,busy=false,false
local frames={}
local hooks={}
local function log(s) print('[PBZWeaponUpgradeTransfer] '..s..'\n') end
local function valid(o) return o~=nil and o:IsValid() end
local function unbox(v)
    if type(v)=='userdata' and v.type and v:type()=='RemoteUnrealParam' then return v:get() end
    return v
end
local function name(v) return unbox(v):ToString() end
local function plainMap(t)
    local result={}
    -- Struct out-params contain a Lua table with boxed key/value entries in UE4SS 1195.
    for k,v in pairs(t) do result[name(k)]=unbox(v) end
    return result
end
local function slots(b,normal)
    local result={}
    local a=normal and b.MainWeapons or b.ShaqiWeapons
    a:ForEach(function(i,v) result[i]=name(v) end)
    return result
end
local function player(b)
    local pc=UE.GetPlayerController()
    if not valid(pc) or not valid(pc.Pawn) then return end
    local p=pc.Pawn
    if p:GetClass():GetFName():ToString()~='BP_Renewal_Hun_C' then return end
    if p.AttributeSetBase.Health.CurrentValue<=0 then return end
    local localBackpack=b:GetBackPackSubsytemByContextObject(p)
    if not valid(localBackpack) or localBackpack:GetFullName()~=b:GetFullName() then return end
    if b.bZlgwBareMode or b:HasForcedWeaponLoadout() or b:HasEquippedWeaponsSnapshot() then return end
    return p
end
function M.adapter(b,p,normal)
    return {
        level=function(id) return b:GetWeaponLevel(FName(id),normal) end,
        maxLevel=function(id) return b:GetWeaponMaxLevel(FName(id),normal) end,
        dust=function() return p:GetCurrentDust() end,
        count=function(id)
            local out={}; b:GetItemNumInfo(FName(id),out,out)
            return assert(out.CurrentNum,'missing inventory count')
        end,
        price=function(id,level)
            local out={}
            local found
            if normal then found=b:GetMainWeaponLevelData(FName(id),level,out)
            else found=b:GetShaChiWeaponLevelData(FName(id),level,out) end
            assert(found==true,'missing upgrade price: '..id..' '..level)
            return {dust=out.ConsumeDust,materials=plainMap(out.Materials)}
        end,
        reset=function(id,level)
            local materials,dust={},{}
            b:ResetWeaponToLevel(FName(id),normal,level,materials,dust)
            return {dust=assert(dust.OutRefundedDust),materials=plainMap(assert(materials.OutRefundedMaterials))}
        end,
        upgrade=function(id,delta) b:UpgradeWeapon(FName(id),normal,delta) end,
        changeItem=function(id,delta)
            if delta>0 then b:AddPropsToBackPack(delta,FName(id),false)
            else b:RemovePropsFromBackPack(-delta,FName(id),true) end
        end,
        changeDust=function(delta) p:ChangeDustNum(delta>0,math.abs(delta)) end,
    }
end
local function before(ctx)
    local frame={}; frames[#frames+1]=frame
    if stopped or busy or #frames>1 then return end
    local ok,err=pcall(function()
        local b=ctx:get()
        if not valid(b) then return end
        local p=player(b)
        if not p then return end
        frame.b=b; frame.p=p
        frame.main=slots(b,true); frame.sha=slots(b,false)
    end)
    if not ok then stopped=true; log('Stopped before transfer: '..tostring(err)) end
end
local function after()
    local frame=table.remove(frames)
    if not frame or not frame.b or stopped or busy or #frames>0 then return end
    busy=true
    local ok,err=pcall(function()
        local b,p=frame.b,frame.p
        if not valid(b) or not valid(p) or not player(b) then return end
        for _,normal in ipairs({true,false}) do
            local current=slots(b,normal)
            local old,new=Core.replacement(normal and frame.main or frame.sha,current)
            if old and new then
                local fallback=1
                for _,id in pairs(current) do
                    if id~='None' and id~=new then
                        fallback=math.max(fallback,b:GetWeaponLevel(FName(id),normal))
                    end
                end
                local result=Core.transfer(M.adapter(b,p,normal),old,new,fallback)
                if result.changed then
                    log(string.format('%s %s %d -> 1; %s %d -> %d; dust %+d%s',normal and 'main' or 'sha',
                        old,result.oldLevel,new,result.newLevel,result.target,result.dustDelta,
                        result.partial and '; insufficient resources for full level' or ''))
                end
            end
        end
    end)
    busy=false
    if not ok then stopped=true; log('Stopped after transfer error: '..tostring(err)) end
end
function M.stop()
    stopped=true
    for _,h in ipairs(hooks) do UnregisterHook(h.path,h.pre,h.post) end
    hooks={}
end
local ok,err=pcall(function()
    local build=StaticFindObject('/Script/Engine.Default__KismetSystemLibrary'):GetBuildVersion():ToString()
    assert(build=='CL-302256_JKS-17280','unverified game build: '..build)
    for _,fn in ipairs({'ReplaceWeaponByIndex','ReplaceWeapon','ReplaceShaqiWeaponByIndex','ReplaceShaChiWeaponByIndex'}) do
        local path='/Script/ProjectPBZ.PBZBackPackSubsystem:'..fn
        local pre,post=RegisterHook(path,before,after)
        hooks[#hooks+1]={path=path,pre=pre,post=post}
    end
end)
if not ok then M.stop(); log('Unsupported interface; disabled: '..tostring(err))
else log('0.1.1 loaded; both slots; level-1 donors use the other equipped weapon level and available inventory; no refund talisman required.') end
return M
