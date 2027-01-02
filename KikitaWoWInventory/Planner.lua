local S=KikitaWoWSort
local L=S.L
local P={};S.Planner=P
local function band(a,b)
    if bit and bit.band then return bit.band(a,b) end
    local n,p=0,1
    while a>0 and b>0 do if a%2==1 and b%2==1 then n=n+p end;a=math.floor(a/2);b=math.floor(b/2);p=p*2 end
    return n
end
function P.Fits(item,slot)
    return not item or slot.family==0 or (type(item.family)=="number" and band(item.family,slot.family)~=0)
end
local function less(a,b,mode)
    local field,dir=mode:match("^(%a+)_(%a+)$")
    local key=({name="name",qty="count",rarity="quality",ilvl="level"})[field] or "name"
    if a[key]~=b[key] then
        if dir=="desc" then return a[key]>b[key] end
        return a[key]<b[key]
    end
    if a.name~=b.name then return a.name<b.name end
    if a.link~=b.link then return a.link<b.link end
    if a.count~=b.count then return a.count>b.count end
    return a.index<b.index
end
local function equal(a,b) return a==b or (a and b and a.link==b.link and a.count==b.count) end
P.Equal=equal
-- Check whether the remaining items can be placed in the remaining slots.
local function feasibility(items,slots)
    -- At most five bag families. Hall's condition over their subsets is cheap
    -- and avoids repeated matching of individual slots on every move.
    local families,index,slotGroup={},{},{}
    for i,slot in ipairs(slots) do
        local group=index[slot.family]
        if not group then group=#families+1;index[slot.family]=group;families[group]=slot end
        slotGroup[i]=group
    end
    local limit=2^#families
    local suffix={};suffix[#items+1]={}
    for mask=0,limit-1 do suffix[#items+1][mask]=0 end
    for i=#items,1,-1 do
        local allowed=0
        for g,slot in ipairs(families) do if P.Fits(items[i],slot) then allowed=allowed+2^(g-1) end end
        suffix[i]={}
        for mask=0,limit-1 do suffix[i][mask]=suffix[i+1][mask]+(band(allowed,mask)==allowed and 1 or 0) end
    end
    return function(first,free)
        local counts={};for g=1,#families do counts[g]=0 end
        for i=1,#slots do if free[i] then counts[slotGroup[i]]=counts[slotGroup[i]]+1 end end
        local capacity={[0]=0}
        for mask=1,limit-1 do
            local g=1;while math.floor(mask/2^(g-1))%2==0 do g=g+1 end
            capacity[mask]=capacity[mask-2^(g-1)]+counts[g]
            if suffix[first][mask]>capacity[mask] then return false end
        end
        return suffix[first][0]==0
    end
end
function P.Build(snapshot,schema)
    local valid,reason=S.Schema.Validate(schema);if not valid then return nil,reason end
    local slots=snapshot.slots
    local buckets,other={},{}
    for i,rule in ipairs(schema.slots) do
        buckets[i]={}
        if rule.kind=="other" then other=i end
    end
    for i,slot in ipairs(slots) do
        if slot.item then
            local item=slot.item;item.index=i
            local group=other
            for j,rule in ipairs(schema.slots) do
                if rule.kind=="rule" and S.Categories.Matches(item,rule) then group=j;break end
            end
            item.group=group
            buckets[group][#buckets[group]+1]=item
        end
    end
    local ordered,tokens={},{}
    for i,rule in ipairs(schema.slots) do
        if rule.kind=="skip" then tokens[#tokens+1]=false
        elseif rule.kind=="rule" or rule.kind=="other" then
            table.sort(buckets[i],function(a,b) return less(a,b,rule.sort) end)
            for _,item in ipairs(buckets[i]) do ordered[#ordered+1]=item;tokens[#tokens+1]=item end
        end
    end
    local free,target,notes={}, {},{}
    for i=1,#slots do free[i]=true end
    local feasible=feasibility(ordered,slots)
    if not feasible(1,free) then return nil,L("plan.noFit") end
    local cursor,idx=1,1
    for _,token in ipairs(tokens) do
        if not token then
            local chosen
            for i=cursor,#slots do if free[i] then
                free[i]=nil
                if feasible(idx,free) then chosen=i;break end
                free[i]=true
            end end
            if chosen then cursor=chosen+1 else notes[#notes+1]=L("plan.skip") end
        else
            local chosen
            for pass=1,2 do
                local low,high=1,#slots
                if pass==1 then low=cursor else high=math.min(cursor-1,#slots) end
                for i=low,high do if free[i] and P.Fits(token,slots[i]) then
                    free[i]=nil
                    if feasible(idx+1,free) then chosen=i;break end
                    free[i]=true
                end end
                if chosen then break end
            end
            if not chosen then return nil,L("plan.failed") end
            target[chosen]=token;cursor=math.max(cursor,chosen+1);idx=idx+1
        end
    end
    return {target=target,ordered=ordered,notes=notes}
end
-- busy: slots with a move still on the way; other moves may start meanwhile.
function P.NextMove(snapshot,schema,busy)
    busy=busy or {}
    local plan,reason=P.Build(snapshot,schema);if not plan then return nil,reason end
    local slots=snapshot.slots
    -- Merge only exact links in the same explicitly stackable group.
    for _,item in ipairs(plan.ordered) do
        local rule=schema.slots[item.group]
        if rule.stack and item.max>1 and item.count<item.max and not busy[item.index] then
            for _,other in ipairs(plan.ordered) do
                if other.index>item.index and not busy[other.index] and other.group==item.group and other.link==item.link and other.count<other.max and P.Fits(other,slots[item.index]) then
                    return {{from=other.index,to=item.index,merge=true}},nil,plan
                end
            end
        end
    end
    local mismatch=false
    for dest=1,#slots do
        local want,have=plan.target[dest],slots[dest].item
        if want and not equal(want,have) then
            mismatch=true
            for src=1,busy[dest] and 0 or #slots do
                local item=slots[src].item
                if src~=dest and not busy[src] and equal(item,want) and not equal(item,plan.target[src]) and P.Fits(item,slots[dest]) then
                    if P.Fits(have,slots[src]) then
                        if not have or item.link~=have.link then return {{from=src,to=dest}},nil,plan end
                        -- WoW merges identical links on pickup. Use an empty buffer for a true swap.
                        for buf=1,#slots do if not busy[buf] and not slots[buf].item and P.Fits(item,slots[buf]) then
                            return {{from=src,to=buf},{from=dest,to=src},{from=buf,to=dest}},nil,plan
                        end end
                        -- A third, different link can temporarily serve as a buffer in a full bag.
                        for buf=1,#slots do
                            local temp=slots[buf].item
                            if buf~=src and buf~=dest and not busy[buf] and temp and temp.link~=item.link and
                                P.Fits(item,slots[buf]) and P.Fits(temp,slots[src]) and P.Fits(temp,slots[dest]) then
                                return {{from=src,to=buf},{from=dest,to=src},{from=buf,to=dest}},nil,plan
                            end
                        end
                    elseif have then
                        for buf=1,#slots do if not busy[buf] and not slots[buf].item and P.Fits(have,slots[buf]) then
                            return {{from=dest,to=buf},{from=src,to=dest}},nil,plan
                        end end
                    end
                end
            end
        end
    end
    if mismatch then return nil,L("plan.stuck"),plan end
    return nil,nil,plan
end
