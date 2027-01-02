-- Takes over the game's bag keys, listens to bag events and registers /kiinv.
local UI=KikitaUI
assert(UI and UI.apiVersion==1,"KikitaUI API 1 required")
local S=KikitaWoWSort
local L=S.L
local installed=false
local originals={}

local function playerBag(id) return type(id)=="number" and id>=0 and id<=4 end
function S.InstallBagCommands()
    if installed then return end
    -- Other bag replacements may own these commands. Do not compete with them;
    -- /kiinv still opens this independent window without a dependency.
    for _,addon in ipairs({"Bagnon","OneBag3","ArkInventory","AdiBags","Combuctor"}) do
        if IsAddOnLoaded(addon) then S.Print(L("bags.conflict",addon));return end
    end
    installed=true
    for _,name in ipairs({"OpenBag","CloseBag","ToggleBag","OpenBackpack","CloseBackpack","ToggleBackpack","OpenAllBags","CloseAllBags"}) do originals[name]=_G[name] end
    for bag=0,4 do originals.CloseBag(bag) end
    -- Only UI commands are redirected. Container APIs and IsBagOpen are untouched.
    OpenBag=function(id,...) if playerBag(id) then S.OpenInventory() else return originals.OpenBag(id,...) end end
    CloseBag=function(id,...) if playerBag(id) then S.AutoCloseInventory() else return originals.CloseBag(id,...) end end
    ToggleBag=function(id,...) if playerBag(id) then S.ToggleInventory() else return originals.ToggleBag(id,...) end end
    OpenBackpack=S.OpenInventory;CloseBackpack=S.AutoCloseInventory;ToggleBackpack=S.ToggleInventory
    OpenAllBags=function(forceOpen)
        local close=S.IsInventoryShown() and not forceOpen
        if close then S.CloseInventory() else S.OpenInventory() end
        -- Bank bags retain the native UI; no bank items enter our grid or sorter.
        if BankFrame and BankFrame:IsShown() then
            for bag=5,11 do if close then originals.CloseBag(bag) else originals.OpenBag(bag) end end
        end
    end
    CloseAllBags=function() S.AutoCloseInventory();return originals.CloseAllBags() end
end

SLASH_KIKITAINVENTORY1="/kiinv"
SlashCmdList.KIKITAINVENTORY=function(message)
    if (message or ""):match("^%s*settings%s*$") then S.OpenSettings() else S.ToggleInventory() end
end

local events=UI.Frame("Frame")
local stopEvents={BANKFRAME_OPENED=true,MERCHANT_SHOW=true,MAIL_SHOW=true,TRADE_SHOW=true,AUCTION_HOUSE_SHOW=true}
for _,name in ipairs({"PLAYER_LOGIN","BAG_UPDATE","ITEM_LOCK_CHANGED","BAG_UPDATE_COOLDOWN","PLAYER_MONEY","PLAYER_REGEN_DISABLED","UNIT_QUEST_LOG_CHANGED","QUEST_LOG_UPDATE","DISPLAY_SIZE_CHANGED","BANKFRAME_OPENED","MERCHANT_SHOW","MAIL_SHOW","TRADE_SHOW","AUCTION_HOUSE_SHOW"}) do events:RegisterEvent(name) end
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then S.LoadInventorySettings();S.InstallBagCommands() end
    if event=="UNIT_QUEST_LOG_CHANGED" then S.Categories.QuestsChanged() end
    if stopEvents[event] and S.IsRunning() then S.Stop(L("stop.container"),"warn") end
    -- One redraw on the next frame for a burst of events.
    if S.IsInventoryShown() then
        events:SetScript("OnUpdate",function(self)
            self:SetScript("OnUpdate",nil)
            S.RefreshInventory()
        end)
    end
end)
