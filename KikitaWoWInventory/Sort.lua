local S=KikitaWoWSort
local L=S.L
local frame=KikitaUI.Frame("Frame","KikitaWoWSortEvents")
-- Moves on different slots run side by side: a job reserves its slots until the
-- server has confirmed every leg of it.
local TICK,PER_TICK,TIMEOUT=0.05,8,4
local running,started,elapsed,moves,jobs,known,topology,blockedAt,seen,sortSchema,sortPinned
local function cursor() return CursorHasItem() or GetCursorInfo() end
local function blocked()
    return InCombatLockdown() or (BankFrame and BankFrame:IsShown()) or (GuildBankFrame and GuildBankFrame:IsShown()) or
        (MerchantFrame and MerchantFrame:IsShown()) or (TradeFrame and TradeFrame:IsShown()) or
        (MailFrame and MailFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
end
local function sig(item) return item and (#item.link..":"..item.link..":"..item.count) or "-" end
local function fingerprint(slots)
    local out={}
    for i,slot in ipairs(slots) do out[i]=slot.bag..":"..slot.slot..":"..slot.family..":"..sig(slot.item) end
    return table.concat(out,"|")
end
-- pinned: set of "bag:slot" cells the sorter does not see at all.
-- live: locked slots are reported instead of failing the whole read.
function S.Snapshot(pinned,live)
    local slots,shape={},{}
    for bag=0,4 do
        local _,family=GetContainerNumFreeSlots(bag)
        family=family or 0
        local size=GetContainerNumSlots(bag) or 0
        shape[#shape+1]=bag..":"..size..":"..family
        for slot=1,size do
          if not (pinned and pinned[bag..":"..slot]) then
            local texture,count,locked,_,_,_,link=GetContainerItemInfo(bag,slot)
            if locked and not live then return nil,"locked" end
            if not link and GetContainerItemLink then link=GetContainerItemLink(bag,slot) end
            if not link and (texture or count) then return nil,"uncached" end
            local item
            if link then
                item=S.Categories.ReadItem(bag,slot,link,count)
                if not item or (family~=0 and item.family==nil) then return nil,"uncached" end
            end
            slots[#slots+1]={bag=bag,slot=slot,family=family,item=item,locked=locked and true or false}
          end
        end
    end
    return {slots=slots,fingerprint=fingerprint(slots),topology=table.concat(shape,"|")}
end
-- Changes `slots` the way the game will after this leg; false if it cannot happen.
local function apply(slots,leg)
    local a,b=slots[leg.from],slots[leg.to]
    if not a or not b or not a.item or not S.Planner.Fits(a.item,b) then return false end
    if leg.merge then
        if not b.item or a.item.link~=b.item.link or b.item.count>=b.item.max then return false end
        local n=math.min(a.item.count,b.item.max-b.item.count)
        b.item.count=b.item.count+n;a.item.count=a.item.count-n
        if a.item.count==0 then a.item=nil end
    else
        if not S.Planner.Fits(b.item,a) or (b.item and a.item.link==b.item.link) then return false end
        a.item,b.item=b.item,a.item
    end
    return true
end
function S.IsRunning() return running and true or false end
function S.Stop(message,kind)
    running=false;jobs=nil;known=nil
    frame:SetScript("OnUpdate",nil)
    if message then S.Notify(message,kind or "danger");S.Diagnostics.Add(message) end
    if S.RefreshInventory then S.RefreshInventory() end
end
-- The confirmed contents: what the planner and the next legs work from.
local function settled(snapshot)
    local slots={}
    for i,slot in ipairs(snapshot.slots) do
        slots[i]={bag=slot.bag,slot=slot.slot,family=slot.family,item=known[i] and S.Copy(known[i]) or nil}
    end
    return slots
end
-- Sends the current leg of a job to the server.
local function perform(snapshot,job)
    local leg=job.legs[job.step]
    local a,b=snapshot.slots[leg.from],snapshot.slots[leg.to]
    local goal=settled(snapshot)
    if not apply(goal,leg) then return nil,L("move.gone") end
    S.Diagnostics.Add(L("log.move",a.bag,a.slot,b.bag,b.slot)..(leg.merge and (" "..L("log.stack")) or ""))
    PickupContainerItem(a.bag,a.slot)
    if not CursorHasItem() then return nil,L("move.pickup") end
    PickupContainerItem(b.bag,b.slot)
    if CursorHasItem() then PickupContainerItem(a.bag,a.slot) end
    if CursorHasItem() then return nil,L("move.stuck") end
    moves=moves+1
    job.waiting={at=GetTime(),from=goal[leg.from].item,to=goal[leg.to].item,
        before={sig(known[leg.from]),sig(known[leg.to])}}
    return true
end
-- Takes confirmed legs off their jobs. Returns an error to stop with.
local function confirm(snapshot)
    for i=#jobs,1,-1 do
        local job=jobs[i]
        local wait=job.waiting
        if wait then
            local leg=job.legs[job.step]
            local a,b=snapshot.slots[leg.from],snapshot.slots[leg.to]
            if not a.locked and not b.locked and sig(a.item)==sig(wait.from) and sig(b.item)==sig(wait.to) then
                known[leg.from],known[leg.to]=wait.from,wait.to
                job.waiting=nil;job.step=job.step+1
                if not job.legs[job.step] then table.remove(jobs,i) end
            elseif GetTime()-wait.at>TIMEOUT then
                local untouched=sig(a.item)==wait.before[1] and sig(b.item)==wait.before[2]
                return untouched and L("stop.timeout") or L("stop.changedMove")
            end
        end
    end
end
local function reserved()
    local busy={}
    for _,job in ipairs(jobs) do
        for _,leg in ipairs(job.legs) do busy[leg.from]=true;busy[leg.to]=true end
    end
    return busy
end
local function finish(snapshot,plan)
    S.Diagnostics.Snapshot(L("log.after"),snapshot)
    local note=plan and #plan.notes>0 and (" "..L("sort.skipped")) or ""
    S.Stop(L("sort.done",moves)..note,"ok")
end
local function update(_,delta)
    elapsed=elapsed+delta
    if elapsed<TICK then return end
    elapsed=0
    if blocked() then S.Stop(L("stop.interrupted"));return end
    if cursor() then S.Stop(L("stop.cursor"));return end
    if GetTime()-started>90 or moves>=2000 then S.Stop(L("stop.limit"));return end
    local snapshot,reason=S.Snapshot(sortPinned,true)
    if not snapshot then
        blockedAt=blockedAt or GetTime()
        if GetTime()-blockedAt>8 then S.Stop(reason=="locked" and L("stop.locked") or L("stop.uncached")) end
        return
    end
    if topology~=snapshot.topology then S.Stop(L("stop.topology"));return end
    local failed=confirm(snapshot)
    if failed then S.Stop(failed);return end
    -- A slot no move is waiting on must hold what we last saw there.
    local moving={}
    for _,job in ipairs(jobs) do
        if job.waiting then moving[job.legs[job.step].from]=true;moving[job.legs[job.step].to]=true end
    end
    local busy,locked=reserved(),false
    for i,slot in ipairs(snapshot.slots) do
        if not moving[i] then
            if sig(slot.item)~=sig(known[i]) then S.Stop(L("stop.changed"));return end
            if slot.locked then busy[i]=true;locked=true end
        end
    end
    local sent=0
    for _,job in ipairs(jobs) do
        local leg=job.legs[job.step]
        if not job.waiting and sent<PER_TICK and not snapshot.slots[leg.from].locked and not snapshot.slots[leg.to].locked then
            local ok,err=perform(snapshot,job)
            if not ok then S.Stop(err);return end
            sent=sent+1
        end
    end
    -- The state every job will leave behind: new moves are planned from it.
    local ahead={slots=settled(snapshot)}
    for _,job in ipairs(jobs) do
        for step=job.step,#job.legs do apply(ahead.slots,job.legs[step]) end
    end
    if #jobs==0 and not locked then
        local state=fingerprint(ahead.slots)
        if seen[state] then S.Stop(L("stop.loop"));return end
        seen[state]=true
    end
    while sent<PER_TICK do
        local legs,err,plan=S.Planner.NextMove(ahead,sortSchema,busy)
        if not legs then
            if #jobs==0 and not locked then
                if err then S.Stop(err) else finish(snapshot,plan) end
                return
            end
            break
        end
        local job={legs=legs,step=1}
        jobs[#jobs+1]=job
        for _,leg in ipairs(legs) do busy[leg.from]=true;busy[leg.to]=true end
        local ok,why=perform(snapshot,job)
        if not ok then S.Stop(why);return end
        sent=sent+1
        for _,leg in ipairs(legs) do apply(ahead.slots,leg) end
    end
    -- Nothing confirmed and nothing sent for long: slots stay locked.
    if sent==0 and #jobs==0 then
        blockedAt=blockedAt or GetTime()
        if GetTime()-blockedAt>8 then S.Stop(L("stop.locked")) end
    else blockedAt=nil end
end
function S.Start()
    if running then S.Stop(L("stop.user"),"warn");return end
    if blocked() then S.Notify(L("sort.blocked"),"danger");return end
    if cursor() then S.Notify(L("sort.freeCursor"),"warn");return end
    S.Categories.Build();S.Categories.ResetCache()
    local schema=S.GetSettings()
    local ok,err=S.Categories.CheckSchema(schema)
    if not ok then S.Notify(err,"danger");return end
    sortPinned=S.GetViewSettings().pinned
    local snapshot,reason=S.Snapshot(sortPinned)
    if not snapshot then S.Notify(reason=="locked" and L("sort.locked") or L("sort.uncached"),"warn");return end
    if S.ClearNotice then S.ClearNotice() end
    running=true;started=GetTime();elapsed=0;moves=0;jobs={};known={}
    for i,slot in ipairs(snapshot.slots) do known[i]=slot.item end
    topology=snapshot.topology;sortSchema=schema;blockedAt=nil;seen={}
    S.Diagnostics.Begin(schema,snapshot)
    frame:SetScript("OnUpdate",update)
    if S.RefreshInventory then S.RefreshInventory() end
end
for _,event in ipairs({"PLAYER_REGEN_DISABLED","BANKFRAME_OPENED","GUILDBANKFRAME_OPENED","MERCHANT_SHOW","MAIL_SHOW","TRADE_SHOW","AUCTION_HOUSE_SHOW"}) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent",function() if running then S.Stop(L("stop.interrupted")) end end)
SLASH_KIKITASORT1="/kisort"
SLASH_KIKITASORT2="/sqs"
SlashCmdList.KIKITASORT=S.Start
