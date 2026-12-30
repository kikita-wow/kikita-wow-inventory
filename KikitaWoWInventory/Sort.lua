local S=KikitaWoWSort
local frame=KikitaUI.Frame("Frame","KikitaWoWSortEvents")
local running,started,elapsed,moves,waiting,sequence,topology,blockedAt,seen,lastFingerprint,sortSchema
local function cursor() return CursorHasItem() or GetCursorInfo() end
local function blocked()
    return InCombatLockdown() or (BankFrame and BankFrame:IsShown()) or (GuildBankFrame and GuildBankFrame:IsShown()) or
        (MerchantFrame and MerchantFrame:IsShown()) or (TradeFrame and TradeFrame:IsShown()) or
        (MailFrame and MailFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
end
local function fingerprint(slots)
    local out={}
    for i,slot in ipairs(slots) do
        local item=slot.item
        out[i]=slot.bag..":"..slot.slot..":"..slot.family..":"..(item and (#item.link..":"..item.link..":"..item.count) or "-")
    end
    return table.concat(out,"|")
end
function S.Snapshot()
    local slots,shape={},{}
    for bag=0,4 do
        local _,family=GetContainerNumFreeSlots(bag)
        family=family or 0
        local size=GetContainerNumSlots(bag) or 0
        shape[#shape+1]=bag..":"..size..":"..family
        for slot=1,size do
            local texture,count,locked,_,_,_,link=GetContainerItemInfo(bag,slot)
            if locked then return nil,"locked" end
            if not link and GetContainerItemLink then link=GetContainerItemLink(bag,slot) end
            if not link and (texture or count) then return nil,"uncached" end
            local item
            if link then
                item=S.Categories.ReadItem(bag,slot,link,count)
                if not item or (family~=0 and item.family==nil) then return nil,"uncached" end
            end
            slots[#slots+1]={bag=bag,slot=slot,family=family,item=item}
        end
    end
    return {slots=slots,fingerprint=fingerprint(slots),topology=table.concat(shape,"|")}
end
local function expected(snapshot,leg)
    local slots=S.Copy(snapshot.slots)
    local a,b=slots[leg.from],slots[leg.to]
    if not a or not b or not a.item or not S.Planner.Fits(a.item,b) then return nil end
    if leg.merge then
        if not b.item or a.item.link~=b.item.link or b.item.count>=b.item.max then return nil end
        local n=math.min(a.item.count,b.item.max-b.item.count)
        b.item.count=b.item.count+n;a.item.count=a.item.count-n
        if a.item.count==0 then a.item=nil end
    else
        if not S.Planner.Fits(b.item,a) or (b.item and a.item.link==b.item.link) then return nil end
        a.item,b.item=b.item,a.item
    end
    return fingerprint(slots)
end
function S.IsRunning() return running and true or false end
function S.Stop(message)
    running=false;waiting=nil;sequence=nil
    frame:SetScript("OnUpdate",nil)
    if message then S.Print(message);S.Diagnostics.Add(message) end
    if S.RefreshInventory then S.RefreshInventory() end
end
local function perform(snapshot,leg)
    local a,b=snapshot.slots[leg.from],snapshot.slots[leg.to]
    local goal=expected(snapshot,leg)
    if not goal then return nil,"Перемещение больше недоступно." end
    S.Diagnostics.Add("Шаг "..a.bag..":"..a.slot.." → "..b.bag..":"..b.slot..(leg.merge and " (стопка)" or ""))
    PickupContainerItem(a.bag,a.slot)
    if not CursorHasItem() then return nil,"Не удалось поднять предмет." end
    PickupContainerItem(b.bag,b.slot)
    if CursorHasItem() then PickupContainerItem(a.bag,a.slot) end
    if CursorHasItem() then return nil,"Предмет остался на курсоре. Верните его в сумку вручную." end
    return goal
end
local function update(_,delta)
    elapsed=elapsed+delta
    if elapsed<0.15 then return end
    elapsed=0
    if blocked() then S.Stop("Сортировка остановлена: открыт другой интерфейс или начался бой.");return end
    if cursor() then S.Stop("Курсор занят. Сортировка остановлена.");return end
    if GetTime()-started>90 or moves>=2000 then S.Stop("Достигнут предел времени или перемещений.");return end
    local snapshot,reason=S.Snapshot()
    if not snapshot then
        blockedAt=blockedAt or GetTime()
        if GetTime()-blockedAt>8 then S.Stop(reason=="locked" and "Предметы долго заблокированы." or "Данные предметов не загрузились.") end
        return
    end
    blockedAt=nil
    if topology~=snapshot.topology then S.Stop("Состав сумок изменился. Запустите сортировку заново.");return end
    if waiting then
        if snapshot.fingerprint==waiting.goal then lastFingerprint=waiting.goal;waiting=nil
        elseif snapshot.fingerprint~=waiting.before then S.Stop("Содержимое сумок изменилось во время перемещения.");return
        elseif GetTime()-waiting.at>4 then S.Stop("Сервер не подтвердил перемещение.");return
        else return end
    end
    if snapshot.fingerprint~=lastFingerprint then S.Stop("Содержимое сумок изменилось. Запустите сортировку заново.");return end
    if not sequence or #sequence==0 then
        if seen[snapshot.fingerprint] then S.Stop("Обнаружен повтор раскладки. Сортировка остановлена.");return end
        seen[snapshot.fingerprint]=true
        local legs,err,plan=S.Planner.NextMove(snapshot,sortSchema)
        if not legs then
            if err then S.Stop(err) else
                S.Diagnostics.Snapshot("После сортировки",snapshot)
                local note=plan and #plan.notes>0 and " Пропуск не поместился." or ""
                S.Stop("Готово. Перемещений: "..moves.."."..note)
            end
            return
        end
        sequence=legs
    end
    local leg=table.remove(sequence,1)
    local goal,err=perform(snapshot,leg)
    if not goal then S.Stop(err);return end
    moves=moves+1
    waiting={before=snapshot.fingerprint,goal=goal,at=GetTime()}
end
function S.Start()
    if running then S.Stop("Сортировка остановлена.");return end
    if blocked() then S.Print("Закройте банк, торговлю, почту и аукцион. Сортировка недоступна в бою.");return end
    if cursor() then S.Print("Сначала освободите курсор.");return end
    S.Categories.Build();S.Categories.ResetCache()
    local schema=S.GetSettings()
    local ok,err=S.Categories.CheckSchema(schema)
    if not ok then S.Print(err);return end
    local snapshot,reason=S.Snapshot()
    if not snapshot then S.Print(reason=="locked" and "Предметы заблокированы. Повторите позже." or "Данные предметов ещё не загрузились.");return end
    running=true;started=GetTime();elapsed=0;moves=0;waiting=nil;sequence=nil
    topology=snapshot.topology;lastFingerprint=snapshot.fingerprint;sortSchema=schema;blockedAt=nil;seen={}
    S.Diagnostics.Begin(schema,snapshot)
    frame:SetScript("OnUpdate",update)
    if S.RefreshInventory then S.RefreshInventory() end
end
for _,event in ipairs({"PLAYER_REGEN_DISABLED","BANKFRAME_OPENED","GUILDBANKFRAME_OPENED","MERCHANT_SHOW","MAIL_SHOW","TRADE_SHOW","AUCTION_HOUSE_SHOW"}) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent",function() if running then S.Stop("Сортировка остановлена: открыт другой интерфейс или начался бой.") end end)
SLASH_KIKITASORT1="/kisort"
SLASH_KIKITASORT2="/sqs"
SlashCmdList.KIKITASORT=S.Start
