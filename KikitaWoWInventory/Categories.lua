local S=KikitaWoWSort
local C={};S.Categories=C
local classes,byName,subNames,questCache,ambiguousSubs={},{},{},{},{}
local tooltip
local qualityNames={[0]="Низкое",[1]="Обычное",[2]="Необычное",[3]="Редкое",[4]="Эпическое",[5]="Легендарное",[6]="Артефакт",[7]="Наследуемое"}
function C.Build()
    classes,byName,subNames,ambiguousSubs={},{},{},{}
    if not GetAuctionItemClasses then return false end
    local names={GetAuctionItemClasses()}
    for index,name in ipairs(names) do
        if type(name)=="string" then
            classes[index]=name
            if byName[name]~=nil then byName[name]=false else byName[name]=index end
            local subs=GetAuctionItemSubClasses and {GetAuctionItemSubClasses(index)} or {}
            subNames[index]={}
            local seen={};ambiguousSubs[index]={}
            for sub,label in ipairs(subs) do
                if type(label)=="string" then
                    subNames[index][sub]=label
                    if seen[label] then ambiguousSubs[index][label]=true end
                    seen[label]=true
                end
            end
        end
    end
    return #classes>0
end
function C.ResetCache() questCache={} end
local function isQuest(bag,slot,link,class)
    if GetContainerItemQuestInfo then
        local flagged,id=GetContainerItemQuestInfo(bag,slot)
        if flagged or id then return true end
    end
    -- The 3.3.5 auction class 12 is Quest. Compare the localized client label.
    if classes[12] and class==classes[12] then return true end
    if questCache[link]~=nil then return questCache[link] end
    if not tooltip and KikitaUI and UIParent then tooltip=KikitaUI.Frame("GameTooltip","KikitaInventoryScanTooltip",UIParent,"GameTooltipTemplate") end
    if not tooltip then return false end
    tooltip:SetOwner(UIParent,"ANCHOR_NONE");tooltip:ClearLines();tooltip:SetBagItem(bag,slot)
    local found=false
    for i=1,tooltip:NumLines() do
        local line=_G["KikitaInventoryScanTooltipTextLeft"..i]
        local text=line and line:GetText()
        if text and ((ITEM_BIND_QUEST and text:find(ITEM_BIND_QUEST,1,true)) or
            (ITEM_STARTS_QUEST and text:find(ITEM_STARTS_QUEST,1,true))) then found=true;break end
    end
    local lines=tooltip:NumLines();tooltip:Hide()
    if lines>0 then questCache[link]=found end
    return found
end
function C.ReadItem(bag,slot,link,count)
    local name,_,quality,level,_,class,sub,maximum,equip=GetItemInfo(link)
    if not name or quality==nil or level==nil or not class or not sub or not maximum then return nil,"uncached" end
    local classId=byName[class] or nil
    local subId
    if classId and subNames[classId] then
        for index,label in pairs(subNames[classId]) do if label==sub then if subId then subId=nil;break end;subId=index end end
    end
    local family=GetItemFamily and GetItemFamily(link) or nil
    return {name=name,link=link,count=count or 1,quality=quality,level=level,max=maximum,
        class=classId,sub=subId,quest=isQuest(bag,slot,link,class),family=family,equip=equip}
end
function C.Matches(item,rule)
    if rule.kind~="rule" then return false end
    if rule.rarity~="all" and item.quality~=rule.rarity then return false end
    local c=rule.category
    if c.kind=="quest" then return item.quest end
    if c.kind=="quality" then return true end
    return c.kind=="auction" and item.class==c.class and (not c.sub or item.sub==c.sub)
end
function C.Value(category,rarity)
    if category.kind=="quest" then return "quest" end
    if category.kind=="quality" then return "q:"..tostring(rarity) end
    return "a:"..category.class..(category.sub and (":"..category.sub) or "")
end
function C.Parse(value)
    if value=="quest" then return {kind="quest"},"all" end
    local q=type(value)=="string" and value:match("^q:(%d+)$")
    if q and tonumber(q)<=7 then return {kind="quality"},tonumber(q) end
    local a,b
    if type(value)=="string" then a,b=value:match("^a:(%d+):(%d+)$") end
    if not a and type(value)=="string" then a=value:match("^a:(%d+)$") end
    if a then return {kind="auction",class=tonumber(a),sub=tonumber(b)},"all" end
end
function C.Tree()
    local tree={{value="empty",label="Пустая ячейка"},{value="skip",label="Пропуск одной клетки"},
        {value="quest",label="Квестовые"}}
    local quality={}
    for i=0,7 do quality[#quality+1]={value="q:"..i,label=(_G["ITEM_QUALITY"..i.."_DESC"] or qualityNames[i]).." ("..i..")"} end
    tree[#tree+1]={label="По редкости",children=quality}
    for i,name in ipairs(classes) do if byName[name]==i then
        local children={{value="a:"..i,label="Все · "..name}}
        for j,label in ipairs(subNames[i] or {}) do if not ambiguousSubs[i][label] then children[#children+1]={value="a:"..i..":"..j,label=label} end end
        tree[#tree+1]={label=name,children=children}
    end end
    return tree
end
function C.Available() return #classes>0 end
function C.CheckSchema(schema)
    for _,slot in ipairs(schema.slots) do
        local c=slot.category
        if c and c.kind=="auction" and (not classes[c.class] or byName[classes[c.class]]~=c.class or
            (c.sub and (not (subNames[c.class] and subNames[c.class][c.sub]) or ambiguousSubs[c.class][subNames[c.class][c.sub]]))) then
            return nil,"Категория аукциона недоступна в этом клиенте. Обновите список категорий или измените схему."
        end
    end
    return true
end
function C.Label(value)
    for _,node in ipairs(C.Tree()) do
        if node.value==value then return node.label end
        for _,child in ipairs(node.children or {}) do if child.value==value then return node.label.." / "..child.label end end
    end
    return "Категория недоступна: "..tostring(value)
end
function C.SortTree()
    return {
        {label="Название",children={{value="name_asc",label="От А до Я"},{value="name_desc",label="От Я до А"}}},
        {label="Количество",children={{value="qty_asc",label="По возрастанию"},{value="qty_desc",label="По убыванию"}}},
        {label="Редкость",children={{value="rarity_asc",label="По возрастанию"},{value="rarity_desc",label="По убыванию"}}},
        {label="Уровень предмета",children={{value="ilvl_asc",label="По возрастанию"},{value="ilvl_desc",label="По убыванию"}}},
    }
end
function C.SortLabel(value)
    for _,group in ipairs(C.SortTree()) do for _,entry in ipairs(group.children) do
        if entry.value==value then return group.label.." / "..entry.label end
    end end
    return value
end
