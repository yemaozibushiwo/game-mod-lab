-- Engine-independent transaction policy. No operation yields or saves mid-transfer.
local M = {}
local function integer(n)
    assert(type(n)=='number' and n==math.floor(n) and n>=0 and n<=2147483647, 'invalid amount')
    return n
end
local function add(a,b,sign)
    for k,v in pairs(b) do a[k]=(a[k] or 0)+integer(v)*(sign or 1) end
end
local function equal(a,b)
    for k,v in pairs(a) do if v~=(b[k] or 0) then return false end end
    for k,v in pairs(b) do if v~=(a[k] or 0) then return false end end
    return true
end
function M.replacement(before,after)
    local old,new={},{}
    local a,b={},{}
    for _,id in pairs(before) do if id~='None' then a[id]=true end end
    for _,id in pairs(after) do if id~='None' then b[id]=true end end
    for id in pairs(a) do if not b[id] then old[#old+1]=id end end
    for id in pairs(b) do if not a[id] then new[#new+1]=id end end
    if #old==1 and #new==1 then return old[1],new[1] end
end
function M.quote(api,id,first,last)
    local result={dust=0,materials={}}
    for level=first,last do
        local row=api.price(id,level)
        result.dust=integer(result.dust+integer(row.dust))
        add(result.materials,row.materials)
    end
    return result
end
function M.transfer(api,old,new,fallbackLevel)
    assert(old~=new,'same weapon')
    local oldLevel,newLevel=integer(api.level(old)),integer(api.level(new))
    assert(oldLevel>=1 and newLevel>=1,'weapon not owned')
    -- A manually refunded/empty reinforcement budget must not disable a slot.
    -- Only use the other equipped weapon as the goal when the donor is level 1.
    local goal=oldLevel>1 and oldLevel or integer(fallbackLevel or 1)
    if oldLevel==1 and goal<=newLevel then return {changed=false} end
    local refund=M.quote(api,old,2,oldLevel)
    local snapshot={dust=integer(api.dust()),materials={}}
    local balance={dust=integer(snapshot.dust+refund.dust),materials={}}
    local function ensure(items)
        for id in pairs(items) do
            if snapshot.materials[id]==nil then
                snapshot.materials[id]=integer(api.count(id))
                balance.materials[id]=integer(snapshot.materials[id]+(refund.materials[id] or 0))
            end
        end
    end
    ensure(refund.materials)
    local target=newLevel
    local maxLevel=integer(api.maxLevel(new))
    assert(maxLevel>=newLevel and maxLevel<=100,'unsupported weapon level cap')
    for level=newLevel+1,math.min(goal,maxLevel) do
        local price=api.price(new,level)
        integer(price.dust); ensure(price.materials)
        local enough=balance.dust>=price.dust
        for id,qty in pairs(price.materials) do
            integer(qty)
            if balance.materials[id]<qty then enough=false end
        end
        if not enough then break end
        balance.dust=balance.dust-price.dust
        add(balance.materials,price.materials,-1)
        target=level
    end
    if oldLevel==1 and target==newLevel then return {changed=false,partial=true} end
    local function verify(economy,oldWant,newWant)
        assert(api.level(old)==oldWant and api.level(new)==newWant,'level verification failed')
        assert(api.dust()==economy.dust,'dust verification failed')
        for id,qty in pairs(economy.materials) do assert(api.count(id)==qty,'material verification failed: '..id) end
    end
    local function settle(economy)
        for id,qty in pairs(economy.materials) do
            local delta=qty-api.count(id)
            if delta~=0 then api.changeItem(id,delta) end
        end
        local delta=economy.dust-api.dust()
        if delta~=0 then api.changeDust(delta) end
    end
    local ok,err=pcall(function()
        if oldLevel>1 then
            local actual=api.reset(old,1)
            assert(actual.dust==refund.dust and equal(actual.materials,refund.materials),'native refund changed')
        end
        -- Both native calls change levels/effects only. Currency is settled once below.
        if target>newLevel then api.upgrade(new,target-newLevel) end
        settle(balance)
        verify(balance,1,target)
    end)
    if not ok then
        local rolled,rollbackError=pcall(function()
            for _,entry in ipairs({{old,oldLevel},{new,newLevel}}) do
                local now=api.level(entry[1])
                if now>entry[2] then api.reset(entry[1],entry[2])
                elseif now<entry[2] then api.upgrade(entry[1],entry[2]-now) end
            end
            settle(snapshot)
            verify(snapshot,oldLevel,newLevel)
        end)
        error(tostring(err)..'; rollback='..tostring(rolled)..(rolled and '' or ': '..tostring(rollbackError)))
    end
    return {changed=true,oldLevel=oldLevel,newLevel=newLevel,target=target,
        dustDelta=balance.dust-snapshot.dust,partial=target<math.min(goal,maxLevel)}
end
return M
