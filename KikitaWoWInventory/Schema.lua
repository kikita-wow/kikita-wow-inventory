local S = KikitaWoWSort
local Schema = {}; S.Schema = Schema
local sorts = {name_asc=true,name_desc=true,qty_asc=true,qty_desc=true,rarity_asc=true,rarity_desc=true,ilvl_asc=true,ilvl_desc=true}
Schema.Sorts = sorts
local function integer(n, low, high) return S.Finite(n) and n%1==0 and n>=low and n<=high end
local function fields(t, allowed)
    if type(t)~="table" then return false end
    for k in pairs(t) do if not allowed[k] then return false end end
    return true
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
    if not fields(data,{columns=true,scale=true,debug=true,keys=true,slots=true}) then return nil,"Неверная структура схемы." end
    if not integer(data.columns,8,16) or not S.Finite(data.scale) or data.scale<0.7 or data.scale>1.3 or type(data.debug)~="boolean" then
        return nil,"Проверьте колонки, масштаб и режим диагностики."
    end
    if type(data.keys)~="table" or #data.keys>2 then return nil,"Неверный список клавиш." end
    local keys, count={},0
    for index,key in pairs(data.keys) do
        if not integer(index,1,2) or type(key)~="string" or #key<1 or #key>64 or key~=key:upper() or key:find('[%z\1-\31]') or keys[key] then return nil,"Неверная привязка клавиши." end
        keys[key]=true;count=count+1
    end
    if count~=#data.keys then return nil,"Разреженный список клавиш." end
    if type(data.slots)~="table" or #data.slots<1 or #data.slots>240 then return nil,"Размер схемы должен быть от 1 до 240 ячеек." end
    local other,slots=0,0
    for i,slot in pairs(data.slots) do
        if not integer(i,1,#data.slots) or type(slot)~="table" then return nil,"Разреженная схема." end
        slots=slots+1
        if slot.kind=="other" then
            other=other+1
            if not fields(slot,{kind=true,sort=true,stack=true}) or not sorts[slot.sort] or type(slot.stack)~="boolean" then return nil,"Неверное правило «Остальное»." end
        elseif slot.kind=="rule" then
            if not fields(slot,{kind=true,category=true,rarity=true,sort=true,stack=true}) or not category(slot.category) or
                not (slot.rarity=="all" or integer(slot.rarity,0,7)) or (slot.category.kind=="quality" and slot.rarity=="all") or
                not sorts[slot.sort] or type(slot.stack)~="boolean" then return nil,"Неверное правило категории." end
        elseif slot.kind=="empty" or slot.kind=="skip" then
            if not fields(slot,{kind=true}) then return nil,"Неверная пустая ячейка или пропуск." end
        else return nil,"Неизвестный тип ячейки." end
    end
    if slots~=#data.slots or other~=1 then return nil,"В схеме должна быть ровно одна ячейка «Остальное»." end
    return S.Copy(data)
end
function Schema.Default(size, columns, scale, keys)
    size=math.max(2,math.min(240,size or 40))
    local slots={}
    for i=1,size do slots[i]={kind="empty"} end
    slots[1]={kind="other",sort="name_asc",stack=true}
    slots[2]={kind="rule",category={kind="quest"},rarity="all",sort="name_asc",stack=true}
    return {columns=columns or 10,scale=scale or 1,debug=false,keys=S.Copy(keys or {}),slots=slots}
end
function Schema.Copy(data) return S.Copy(data) end
function Schema.Swap(data,a,b)
    if not integer(a,1,#data.slots) or not integer(b,1,#data.slots) then return nil,"Ячейка вне схемы." end
    data.slots[a],data.slots[b]=data.slots[b],data.slots[a];return true
end
function Schema.Clear(data,index)
    if not integer(index,1,#data.slots) then return nil,"Ячейка вне схемы." end
    if data.slots[index].kind=="other" then return nil,"«Остальное» нельзя удалить." end
    data.slots[index]={kind="empty"};return true
end
function Schema.Resize(data,size)
    if not integer(size,1,240) then return nil,"Размер схемы должен быть от 1 до 240." end
    local result=S.Copy(data)
    if size<#result.slots then
        local other
        for i=size+1,#result.slots do
            local slot=result.slots[i]
            if slot.kind=="other" then other=slot elseif slot.kind~="empty" then return nil,"За новой границей есть правила. Переместите их или очистите." end
        end
        for i=#result.slots,size+1,-1 do result.slots[i]=nil end
        if other then
            local free
            for i=size,1,-1 do if result.slots[i].kind=="empty" then free=i;break end end
            if not free then return nil,"Нет места для ячейки «Остальное»." end
            result.slots[free]=other
        end
    else for i=#result.slots+1,size do result.slots[i]={kind="empty"} end end
    return result
end
