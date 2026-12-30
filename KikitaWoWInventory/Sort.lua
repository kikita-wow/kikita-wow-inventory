local S={version="0.1.0"}
local UI=KikitaUI
assert(UI and UI.apiVersion==1,"KikitaUI API 1 required")
KikitaWoWSort=S
BINDING_HEADER_KIKITA_WOW="Kikita WoW"
BINDING_NAME_KIKITA_WOW_SORT="Сортировать сумки"
local frame=UI.Frame("Frame","KikitaWoWSortEvents")
local tooltip=UI.Frame("GameTooltip","KikitaWoWSortTooltip",UIParent,"GameTooltipTemplate")
local running,waiting,started,elapsed,moves,noChangeAt
local questCache={}

function S.Print(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Kikita Inventory:|r "..text)
end

local function quest(bag,slot,link)
    local flagged,id=GetContainerItemQuestInfo(bag,slot)
    if flagged or id then return true end
    if questCache[link]~=nil then return questCache[link] end
    -- Older 3.3.5 servers do not always set quest flags in the container API.
    tooltip:SetOwner(UIParent,"ANCHOR_NONE")
    tooltip:ClearLines()
    tooltip:SetBagItem(bag,slot)
    local yes=false
    for index=1,tooltip:NumLines() do
        local line=_G["KikitaWoWSortTooltipTextLeft"..index]
        local text=line and line:GetText()
        if text and ((ITEM_BIND_QUEST and text:find(ITEM_BIND_QUEST,1,true)) or
            (ITEM_STARTS_QUEST and text:find(ITEM_STARTS_QUEST,1,true))) then yes=true; break end
    end
    tooltip:Hide()
    questCache[link]=yes
    return yes
end

local function before(a,b)
    if a.quest~=b.quest then return not a.quest end
    if a.kind~=b.kind then return a.kind<b.kind end
    if a.subkind~=b.subkind then return a.subkind<b.subkind end
    if a.quality~=b.quality then return a.quality>b.quality end
    if a.name~=b.name then return a.name<b.name end
    if a.link~=b.link then return a.link<b.link end
    if a.count~=b.count then return a.count>b.count end
    return a.index<b.index
end

function S.Snapshot()
    local groups,parts={},{}
    for bag=0,4 do
        local _,family=GetContainerNumFreeSlots(bag)
        family=family or 0
        groups[family]=groups[family] or {slots={},items={}}
        local group=groups[family]
        for slot=1,GetContainerNumSlots(bag) do
            local _,count,locked,quality,_,_,link=GetContainerItemInfo(bag,slot)
            if locked then return nil,"locked" end
            local item
            if link then
                local name,_,q,_,_,kind,subkind=GetItemInfo(link)
                if not name then return nil,"uncached" end
                item={name=name,link=link,count=count or 1,quality=q or quality or -1,
                    kind=kind or "",subkind=subkind or "",quest=quest(bag,slot,link),index=#group.slots+1}
                group.items[#group.items+1]=item
            end
            group.slots[#group.slots+1]={bag=bag,slot=slot,item=item}
            parts[#parts+1]=tostring(bag)..":"..slot..":"..(link or "")..":"..tostring(count or 0)
        end
    end
    return groups,table.concat(parts,"|")
end

-- Rebuild from the actual server inventory after each operation. A stack merge
-- changes slot contents and invalidates a precomputed swap plan.
function S.NextMove(groups)
    local families={}
    for family in pairs(groups) do families[#families+1]=family end
    table.sort(families)
    for _,family in ipairs(families) do
        local group=groups[family]
        table.sort(group.items,before)
        local target,normal,quests={},0,{}
        for _,item in ipairs(group.items) do
            if item.quest then quests[#quests+1]=item else normal=normal+1; target[normal]=item end
        end
        for index,item in ipairs(quests) do target[#group.slots-#quests+index]=item end
        for index=1,#group.slots do
            local want,have=target[index],group.slots[index].item
            if want and (not have or want.link~=have.link or want.count~=have.count) then
                return group.slots[want.index],group.slots[index]
            end
        end
    end
end

function S.Stop(message)
    running=false; waiting=nil
    frame:SetScript("OnUpdate",nil)
    if message then S.Print(message) end
    if S.RefreshSettings then S.RefreshSettings() end
end

local function update(_,delta)
    elapsed=elapsed+delta
    if elapsed<0.12 then return end
    elapsed=0
    if InCombatLockdown() then S.Stop("Сортировка остановлена: начался бой."); return end
    if CursorHasItem() or GetCursorInfo() then S.Stop("Курсор занят. Освободите его и запустите сортировку снова."); return end
    if GetTime()-started>90 or moves>2000 then S.Stop("Сортировка остановлена по таймауту. Предметы остались в сумках."); return end
    local groups,fingerprint=S.Snapshot()
    if not groups then
        noChangeAt=noChangeAt or GetTime()
        if GetTime()-noChangeAt>8 then S.Stop("Предметы заблокированы или их данные ещё не загрузились. Повторите позже.") end
        return
    end
    noChangeAt=nil
    if waiting then
        if fingerprint==waiting.fingerprint then
            if GetTime()-waiting.at>3 then S.Stop("Сервер не подтвердил перемещение. Повторите сортировку.") end
            return
        end
        waiting=nil
    end
    local source,destination=S.NextMove(groups)
    if not source then S.Stop("Готово. Перемещений: "..moves.."."); return end
    -- An item on the cursor is always returned to its original slot. Never use
    -- ClearCursor or delete/equip/use APIs, including on failure.
    PickupContainerItem(source.bag,source.slot)
    if not CursorHasItem() then S.Stop("Не удалось поднять предмет. Повторите позже."); return end
    PickupContainerItem(destination.bag,destination.slot)
    if CursorHasItem() then PickupContainerItem(source.bag,source.slot) end
    if CursorHasItem() then S.Stop("Перемещение прервано. Верните предмет с курсора в сумку."); return end
    moves=moves+1
    waiting={fingerprint=fingerprint,at=GetTime()}
end

function S.Start()
    if running then S.Stop("Сортировка остановлена."); return end
    if InCombatLockdown() then S.Print("Сортировка недоступна в бою."); return end
    if CursorHasItem() or GetCursorInfo() then S.Print("Сначала освободите курсор."); return end
    if BankFrame and BankFrame:IsShown() or MerchantFrame and MerchantFrame:IsShown() or
        TradeFrame and TradeFrame:IsShown() or MailFrame and MailFrame:IsShown() or
        AuctionFrame and AuctionFrame:IsShown() then
        S.Print("Закройте банк, торговлю, почту и аукцион перед сортировкой."); return
    end
    running=true; started=GetTime(); elapsed=0; moves=0; waiting=nil; noChangeAt=nil; questCache={}
    frame:SetScript("OnUpdate",update)
    if S.RefreshSettings then S.RefreshSettings() end
end
function S.IsRunning() return running and true or false end
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:SetScript("OnEvent",function() if running then S.Stop("Сортировка остановлена: начался бой.") end end)
SLASH_KIKITASORT1="/kisort"
SLASH_KIKITASORT2="/sqs"
SlashCmdList.KIKITASORT=S.Start
