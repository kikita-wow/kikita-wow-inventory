local S=KikitaWoWSort
local L=S.L
local C={};S.Categories=C
local classes,byName,subNames,ambiguousSubs={},{},{},{}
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
local needed
function C.ResetCache() needed=nil end
-- Item names the quests in the log ask for, and the items they hand out to use.
local function readQuests(names)
    for quest=1,(GetNumQuestLogEntries and GetNumQuestLogEntries() or 0) do
        for objective=1,(GetNumQuestLeaderBoards(quest) or 0) do
            local text,kind=GetQuestLogLeaderBoard(objective,quest)
            local name=kind=="item" and text and text:match("^(.-)%s*:%s*%d+%s*/%s*%d+$")
            if name then names[name]=true end
        end
        local link=GetQuestLogSpecialItemInfo and GetQuestLogSpecialItemInfo(quest)
        local name=link and link:match("%[(.-)%]")
        if name then names[name]=true end
    end
end
-- Titles of the sections the player folded in the quest log. The game lists no
-- quests under them.
local function foldedSections()
    local titles,any={},false
    for index=1,(GetQuestLogTitle and GetNumQuestLogEntries() or 0) do
        local title,_,_,_,header,folded=GetQuestLogTitle(index)
        if header and folded then titles[title]=true;any=true end
    end
    return titles,any
end
-- Unfolds everything, reads and folds the same sections back within one frame.
-- Doing that raises QUEST_LOG_UPDATE, which redraws the bags, so the result is
-- kept for a second: a redraw must not unfold again.
local unfolded,unfoldedAt
local function readFolded(titles)
    if unfolded and GetTime()-unfoldedAt<1 then return unfolded end
    unfolded,unfoldedAt={},GetTime()
    local selected=GetQuestLogSelection and GetQuestLogSelection()
    ExpandQuestHeader(0)
    readQuests(unfolded)
    -- From the bottom up, so that the lines above keep their numbers.
    for index=GetNumQuestLogEntries(),1,-1 do
        local title,_,_,_,header=GetQuestLogTitle(index)
        if header and titles[title] then CollapseQuestHeader(index) end
    end
    if selected then SelectQuestLogEntry(selected) end
    return unfolded
end
-- A quest was taken, handed in or moved on: what was read is out of date.
-- Unfolding does not raise that event, so this cannot loop.
function C.QuestsChanged() needed,unfolded=nil,nil end
local function neededNames()
    if needed then return needed end
    local titles,any=foldedSections()
    if any then needed=readFolded(titles) else needed={};readQuests(needed) end
    return needed
end
-- A quest item is one the game marks as such or a quest in the log needs now.
-- The item's class is not enough: it also covers leftovers of any past quest.
-- Returns: quest item, whether it starts a quest not yet taken.
function C.IsQuest(bag,slot,name)
    local flagged,id,active
    if GetContainerItemQuestInfo then flagged,id,active=GetContainerItemQuestInfo(bag,slot) end
    if flagged or id then return true,id and not active and true or false end
    return name~=nil and neededNames()[name]==true,false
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
        class=classId,sub=subId,quest=C.IsQuest(bag,slot,name),family=family,equip=equip}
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
    local tree={{value="empty",label=L("category.empty")},{value="skip",label=L("category.skip")},
        {value="quest",label=L("category.quest")}}
    local quality={}
    for i=0,7 do quality[#quality+1]={value="q:"..i,label=(_G["ITEM_QUALITY"..i.."_DESC"] or L("quality."..i)).." ("..i..")"} end
    tree[#tree+1]={label=L("category.byQuality"),children=quality}
    for i,name in ipairs(classes) do if byName[name]==i then
        local children={{value="a:"..i,label=L("category.all",name)}}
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
            return nil,L("category.stale")
        end
    end
    return true
end
function C.Label(value)
    for _,node in ipairs(C.Tree()) do
        if node.value==value then return node.label end
        for _,child in ipairs(node.children or {}) do if child.value==value then return node.label.." / "..child.label end end
    end
    return L("category.unavailable",tostring(value))
end
function C.SortTree()
    return {
        {label=L("sort.name"),children={{value="name_asc",label=L("sort.az")},{value="name_desc",label=L("sort.za")}}},
        {label=L("sort.qty"),children={{value="qty_asc",label=L("sort.asc")},{value="qty_desc",label=L("sort.desc")}}},
        {label=L("sort.rarity"),children={{value="rarity_asc",label=L("sort.asc")},{value="rarity_desc",label=L("sort.desc")}}},
        {label=L("sort.ilvl"),children={{value="ilvl_asc",label=L("sort.asc")},{value="ilvl_desc",label=L("sort.desc")}}},
    }
end
function C.SortLabel(value)
    for _,group in ipairs(C.SortTree()) do for _,entry in ipairs(group.children) do
        if entry.value==value then return group.label.." / "..entry.label end
    end end
    return value
end
