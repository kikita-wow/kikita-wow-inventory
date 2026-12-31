local UI=KikitaUI
assert(UI and UI.apiVersion==1,"KikitaUI API 1 required")
local S=KikitaWoWSort
KikitaWoWInventory=S
S.addon="KikitaWoWInventory"
local window,content,status,sortButton
local groups,buttons={},{}
local dirty,installed=false,false
local originals={}
local function finite(n) return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge end
-- Each item retains its real (bag, slot) identity. The template provides native
-- use/equip, links, stack splitting, dragging, repair and merchant behavior.
local function itemButton(bag,slot)
    local group=groups[bag]
    if not group then
        group=UI.Frame("Frame",nil,content);group:SetID(bag);group:SetAllPoints(content);groups[bag]=group
    end
    local key=bag..":"..slot
    local b=buttons[key]
    if not b then
        b=UI.Frame("Button","KikitaWoWInventoryBag"..bag.."Item"..slot,group,"ContainerFrameItemButtonTemplate")
        b:SetID(slot);b:SetWidth(36);b:SetHeight(36)
        -- Stop an ongoing sort before manual item operations; never fight the cursor.
        for _,event in ipairs({"OnClick","OnDragStart","OnReceiveDrag"}) do
            local handler=b:GetScript(event)
            if handler then b:SetScript(event,function(self,...)
                if S.IsRunning() then S.Stop("Сортировка остановлена: ручное действие.") end
                return handler(self,...)
            end) end
        end
        buttons[key]=b
    end
    return b
end
local function highlightBags(shown)
    if MainMenuBarBackpackButton then MainMenuBarBackpackButton:SetChecked(shown) end
    for bag=1,4 do
        local b=_G["CharacterBag"..(bag-1).."Slot"]
        if b then b:SetChecked(shown and GetContainerNumSlots(bag)>0) end
    end
end
function S.RefreshInventory()
    if not window or not window:IsShown() then dirty=true;return end
    local total,free=0,0
    local view=S.GetViewSettings()
    for bag=0,4 do
        local size=GetContainerNumSlots(bag)
        local empty=GetContainerNumFreeSlots(bag)
        free=free+(empty or 0)
        for slot=1,size do
            local b=itemButton(bag,slot)
            b:ClearAllPoints();b:SetPoint("TOPLEFT",content,"TOPLEFT",(total%view.columns)*40,-math.floor(total/view.columns)*40)
            total=total+1
            local texture,count,locked,quality,readable=GetContainerItemInfo(bag,slot)
            SetItemButtonTexture(b,texture);SetItemButtonCount(b,count or 0);SetItemButtonDesaturated(b,locked,0.5,0.5,0.5)
            b.hasItem=texture and 1 or nil;b.readable=readable;b.count=count
            local quest,questId,active=GetContainerItemQuestInfo(bag,slot)
            local overlay=_G[b:GetName().."IconQuestTexture"]
            if questId or quest then
                overlay:SetTexture(questId and not active and TEXTURE_ITEM_QUEST_BANG or TEXTURE_ITEM_QUEST_BORDER);overlay:Show()
            else overlay:Hide() end
            if texture then ContainerFrame_UpdateCooldown(bag,b) else _G[b:GetName().."Cooldown"]:Hide() end
            b:Show()
            if GameTooltip:GetOwner()==b then b.UpdateTooltip(b) end
        end
    end
    -- IDs are stable even after a bag is removed or replaced by a smaller bag.
    for key,b in pairs(buttons) do
        local bag,slot=key:match("^(%d+):(%d+)$")
        if tonumber(slot)>GetContainerNumSlots(tonumber(bag)) then b:Hide() end
    end
    local rows=math.max(1,math.ceil(total/view.columns))
    local availableHeight=UIParent:GetHeight()-80
    local scale=math.min(view.scale,availableHeight/(rows*40+124))
    window:SetScale(math.max(0.4,scale));window:SetWidth(view.columns*40+36);window:SetHeight(rows*40+124)
    content:SetWidth(view.columns*40);content:SetHeight(rows*40)
    status:SetText((S.IsRunning() and "Сортировка… · " or "").."Свободно: "..free.." / "..total)
    sortButton:SetText(S.IsRunning() and "Стоп" or "Сортировать")
    dirty=false
end
local function createWindow()
    if window then return end
    local f=UI.Dialog("KikitaWoWInventoryWindow","Kikita WoW Inventory",440,320)
    window=f
    local gear=UI.Button(f,{label="Настройки",width=90,onClick=function() S.OpenSettings() end})
    gear:SetPoint("TOPRIGHT",-34,-42)
    sortButton=UI.Button(f,{label="Сортировать",width=116,variant="primary",onClick=function() S.Start();S.RefreshInventory() end})
    sortButton:SetPoint("TOPLEFT",18,-42)
    local schema=UI.Button(f,{label="Схема",width=68,onClick=function() S.OpenSettings("schema") end})
    schema:SetPoint("LEFT",sortButton,"RIGHT",6,0)
    content=UI.Frame("Frame",nil,f);content:SetPoint("TOPLEFT",18,-82)
    status=UI.Label(f,"",nil,nil,"GameFontHighlightSmall");status:SetPoint("BOTTOMLEFT",18,18)
    f:HookScript("OnDragStop",function()
        local point,_,relativePoint,x,y=f:GetPoint()
        S.SavePosition({point=point,relativePoint=relativePoint,x=x,y=y})
    end)
    f:HookScript("OnShow",function() S.RefreshInventory();highlightBags(true);PlaySound("igBackPackOpen") end)
    f:HookScript("OnHide",function() highlightBags(false);GameTooltip:Hide();if S.IsRunning() then S.Stop("Сортировка остановлена: инвентарь закрыт.") end end)
    local p=S.GetPosition()
    if p then f:ClearAllPoints();f:SetPoint(p.point,UIParent,p.relativePoint,p.x,p.y) end
end
function S.OpenInventory()
    if not UIParent:IsShown() then return end
    if CanOpenPanels and not CanOpenPanels() then return end
    createWindow();window:Show();UI.FocusDialog(window)
end
UI.RegisterView("inventory-bags",S.GetViewStore,function()
    return UI.CaptureDialog(window)
end,function(state)
    S.OpenInventory();UI.RestoreDialog(window,state)
end)
function S.CloseInventory() if window then window:Hide() end end
function S.ToggleInventory()
    if IsOptionFrameOpen and IsOptionFrameOpen() then return end
    if window and window:IsShown() then S.CloseInventory() else S.OpenInventory() end
end
local function playerBag(id) return type(id)=="number" and id>=0 and id<=4 end
function S.InstallBagCommands()
    if installed then return end
    -- Other bag replacements may own these commands. Do not compete with them;
    -- /kiinv still opens this independent window without a dependency.
    for _,addon in ipairs({"Bagnon","OneBag3","ArkInventory","AdiBags","Combuctor"}) do
        if IsAddOnLoaded(addon) then S.Print("Отключите "..addon..", чтобы Inventory открывался обычной клавишей сумок. Пока доступна /kiinv.");return end
    end
    installed=true
    for _,name in ipairs({"OpenBag","CloseBag","ToggleBag","OpenBackpack","CloseBackpack","ToggleBackpack","OpenAllBags","CloseAllBags"}) do originals[name]=_G[name] end
    for bag=0,4 do originals.CloseBag(bag) end
    -- Only UI commands are redirected. Container APIs and IsBagOpen are untouched.
    OpenBag=function(id,...) if playerBag(id) then S.OpenInventory() else return originals.OpenBag(id,...) end end
    CloseBag=function(id,...) if playerBag(id) then S.CloseInventory() else return originals.CloseBag(id,...) end end
    ToggleBag=function(id,...) if playerBag(id) then S.ToggleInventory() else return originals.ToggleBag(id,...) end end
    OpenBackpack=S.OpenInventory;CloseBackpack=S.CloseInventory;ToggleBackpack=S.ToggleInventory
    OpenAllBags=function(forceOpen)
        local close=window and window:IsShown() and not forceOpen
        if close then S.CloseInventory() else S.OpenInventory() end
        -- Bank bags retain the native UI; no bank items enter our grid or sorter.
        if BankFrame and BankFrame:IsShown() then
            for bag=5,11 do if close then originals.CloseBag(bag) else originals.OpenBag(bag) end end
        end
    end
    CloseAllBags=function() S.CloseInventory();return originals.CloseAllBags() end
end
SLASH_KIKITAINVENTORY1="/kiinv"
SlashCmdList.KIKITAINVENTORY=function(message)
    if (message or ""):match("^%s*settings%s*$") then S.OpenSettings() else S.ToggleInventory() end
end
local events=UI.Frame("Frame")
local stopEvents={BANKFRAME_OPENED=true,MERCHANT_SHOW=true,MAIL_SHOW=true,TRADE_SHOW=true,AUCTION_HOUSE_SHOW=true}
for _,name in ipairs({"PLAYER_LOGIN","BAG_UPDATE","ITEM_LOCK_CHANGED","BAG_UPDATE_COOLDOWN","PLAYER_REGEN_DISABLED","UNIT_QUEST_LOG_CHANGED","DISPLAY_SIZE_CHANGED","BANKFRAME_OPENED","MERCHANT_SHOW","MAIL_SHOW","TRADE_SHOW","AUCTION_HOUSE_SHOW"}) do events:RegisterEvent(name) end
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then S.LoadInventorySettings();S.InstallBagCommands() end
    if stopEvents[event] and S.IsRunning() then S.Stop("Сортировка остановлена: открыт другой контейнер или торговля.") end
    if window and window:IsShown() then
        dirty=true
        events:SetScript("OnUpdate",function(self)
            self:SetScript("OnUpdate",nil)
            if dirty then S.RefreshInventory() end
        end)
    end
end)
-- Sort status can change without a BAG_UPDATE (stop, timeout, combat).
local refreshSettings=S.RefreshSettings
S.RefreshSettings=function(...)
    if refreshSettings then refreshSettings(...) end
    if window and window:IsShown() then S.RefreshInventory() end
end
