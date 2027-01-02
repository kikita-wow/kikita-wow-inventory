local S = KikitaWoWSort
local L = S.L
local Schema = {}; S.Schema = Schema
local sorts = {name_asc=true,name_desc=true,qty_asc=true,qty_desc=true,rarity_asc=true,rarity_desc=true,ilvl_asc=true,ilvl_desc=true}
Schema.Sorts = sorts
Schema.MinColumns, Schema.MaxColumns = 8, 24
local function integer(n, low, high) return S.Finite(n) and n%1==0 and n>=low and n<=high end
local function fields(t, allowed)
    if type(t)~="table" then return false end
    for k in pairs(t) do if not allowed[k] then return false end end
    return true
end
local function pinnedCells(list)
    if type(list)~="table" or #list>200 then return false end
    local seen,count={},0
    for index,key in pairs(list) do
        if not integer(index,1,#list) or type(key)~="string" or not key:match("^[0-4]:[1-9]%d?$") or seen[key] then return false end
        seen[key]=true;count=count+1
    end
    return count==#list
end
local function category(c)
    if type(c)~="table" then return false end
    if c.kind=="quest" then return fields(c,{kind=true}) end
    if c.kind=="quality" then return fields(c,{kind=true}) end
    if c.kind=="auction" then
        return fields(c,{kind=true,class=true,sub=true}) and integer(c.class,1,64) and (c.sub==nil or integer(c.sub,1,128))
    end
    return false
end
function Schema.Validate(data)
    if not fields(data,{columns=true,scale=true,debug=true,keys=true,slots=true,pinned=true,schemaWindow=true,keepOpen=true}) then return nil,L("schema.structure") end
    if not integer(data.columns,Schema.MinColumns,Schema.MaxColumns) or not S.Finite(data.scale) or data.scale<0.7 or data.scale>1.3 or type(data.debug)~="boolean" then
        return nil,L("schema.view")
    end
    local size=data.schemaWindow
    if size~=nil and not (fields(size,{width=true,height=true}) and integer(size.width,1,20000) and integer(size.height,1,20000)) then
        return nil,L("schema.view")
    end
    if data.keepOpen~=nil and type(data.keepOpen)~="boolean" then return nil,L("schema.view") end
    if data.pinned~=nil and not pinnedCells(data.pinned) then return nil,L("schema.pinned") end
    if type(data.keys)~="table" or #data.keys>2 then return nil,L("schema.keys") end
    local keys, count={},0
    for index,key in pairs(data.keys) do
        if not integer(index,1,2) or type(key)~="string" or #key<1 or #key>64 or key~=key:upper() or key:find('[%z\1-\31]') or keys[key] then return nil,L("schema.key") end
        keys[key]=true;count=count+1
    end
    if count~=#data.keys then return nil,L("schema.sparseKeys") end
    if type(data.slots)~="table" or #data.slots<1 or #data.slots>240 then return nil,L("schema.size") end
    local other,slots=0,0
    for i,slot in pairs(data.slots) do
        if not integer(i,1,#data.slots) or type(slot)~="table" then return nil,L("schema.sparse") end
        slots=slots+1
        if slot.kind=="other" then
            other=other+1
            if not fields(slot,{kind=true,sort=true,stack=true}) or not sorts[slot.sort] or type(slot.stack)~="boolean" then return nil,L("schema.otherRule") end
        elseif slot.kind=="rule" then
            if not fields(slot,{kind=true,category=true,rarity=true,sort=true,stack=true}) or not category(slot.category) or
                not (slot.rarity=="all" or integer(slot.rarity,0,7)) or (slot.category.kind=="quality" and slot.rarity=="all") or
                not sorts[slot.sort] or type(slot.stack)~="boolean" then return nil,L("schema.rule") end
        elseif slot.kind=="empty" or slot.kind=="skip" then
            if not fields(slot,{kind=true}) then return nil,L("schema.blank") end
        else return nil,L("schema.kind") end
    end
    if slots~=#data.slots or other~=1 then return nil,L("schema.oneOther") end
    local result=S.Copy(data)
    result.pinned=result.pinned or {}
    return result
end
function Schema.Default(size, columns, scale, keys)
    size=math.max(2,math.min(240,size or 10))
    local slots={}
    for i=1,size do slots[i]={kind="empty"} end
    slots[1]={kind="other",sort="name_asc",stack=true}
    slots[2]={kind="rule",category={kind="quest"},rarity="all",sort="name_asc",stack=true}
    return {columns=columns or 10,scale=scale or 1,debug=false,keys=S.Copy(keys or {}),slots=slots,pinned={}}
end
function Schema.Copy(data) return S.Copy(data) end
function Schema.Swap(data,a,b)
    if not integer(a,1,#data.slots) or not integer(b,1,#data.slots) then return nil,L("schema.outside") end
    data.slots[a],data.slots[b]=data.slots[b],data.slots[a];return true
end
function Schema.Clear(data,index)
    if not integer(index,1,#data.slots) then return nil,L("schema.outside") end
    if data.slots[index].kind=="other" then return nil,L("schema.keepOther") end
    data.slots[index]={kind="empty"};return true
end
-- One more empty cell at the end; returns its index.
function Schema.Add(data)
    if #data.slots>=240 then return nil,L("schema.size") end
    data.slots[#data.slots+1]={kind="empty"};return #data.slots
end
-- Takes the cell out; the ones after it move up.
function Schema.Remove(data,index)
    if not integer(index,1,#data.slots) then return nil,L("schema.outside") end
    if data.slots[index].kind=="other" then return nil,L("schema.keepOther") end
    table.remove(data.slots,index);return true
end
