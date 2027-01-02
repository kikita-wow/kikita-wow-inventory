-- The small settings window: sort key, scale and transfer.
local UI=KikitaUI
local S=KikitaWoWSort
local L=S.L
local action="KIKITA_WOW_SORT"
local window,keybind,scale,hint

local function label(parent,text,x,y,tone)
    local l=UI.Label(parent,text,12,tone or "textMuted","GameFontHighlightSmall")
    l:SetPoint("TOPLEFT",x,y)
    return l
end
local function refresh()
    if not window or not window:IsShown() then return end
    local data=S.GetSettings()
    if keybind:GetValue()~=(data.keys[1] or "") then keybind:SetValue(data.keys[1] or "") end
    scale:SetValue(math.floor(data.scale*100+0.5))
    hint:SetText(#data.keys>0 and L("keys.current",table.concat(data.keys,", ")) or L("keys.hint"))
end
function S.ResetSettingsDraft() refresh() end
function S.RefreshSettings() refresh() end

local function apply(key)
    if InCombatLockdown() then S.Print(L("bind.combat"));refresh();return end
    local data=S.GetSettings()
    data.keys=key~="" and {key} or {}
    local plan,reason=S.PrepareImport(data,4)
    if not plan then S.Print(reason);refresh();return end
    local ok,err=plan.apply()
    if not ok then S.Print(err or L("bind.failed")) end
    refresh()
end
-- A key taken by another action is replaced only after the player agrees.
local function bind(key)
    local used=key~="" and (GetBindingAction(key) or "") or ""
    if used=="" or used==action then return apply(key) end
    refresh()
    UI.Confirm({title=L("bind.usedTitle"),text=L("bind.confirm",key,used),acceptLabel=L("bind.replace"),onAccept=function()
        if InCombatLockdown() or (GetBindingAction(key) or "")~=used then S.Print(L("bind.changed"));refresh();return end
        apply(key)
    end})
end

local function create()
    window=UI.Dialog("KikitaWoWInventorySettings",L("button.settings"),392,290,"Kikita WoW Inventory — "..S.version)
    keybind=UI.Keybind(window,"",bind,262,L("settings.sortKey"));keybind:SetPoint("TOPLEFT",16,-76)
    local clear=UI.Button(window,{label=L("button.unbind"),width=90,onClick=function() bind("") end})
    clear:SetPoint("LEFT",keybind,"RIGHT",8,0)
    hint=label(window,"",16,-118)
    scale=UI.Slider(window,360,L("settings.scale"),70,130,5,100,function(v)
        local data=S.GetSettings();data.scale=v/100
        local ok,reason=S.SaveSettings(data)
        if not ok then S.Print(reason or L("save.failed"));refresh() end
    end)
    scale:SetPoint("TOPLEFT",16,-142)
    local line=UI.Divider(window)
    line:SetPoint("TOPLEFT",16,-204);line:SetPoint("TOPRIGHT",-16,-204)
    label(window,L("settings.transfer"),16,-218)
    local export=UI.Button(window,{label=L("button.export"),width=176,onClick=function() KikitaSettingsIO.OpenTransfer(false,"bag-sort") end})
    export:SetPoint("TOPLEFT",16,-240)
    local import=UI.Button(window,{label=L("button.import"),width=176,onClick=function() KikitaSettingsIO.OpenTransfer(true,"bag-sort") end})
    import:SetPoint("TOPRIGHT",-16,-240)
    window:HookScript("OnHide",function() keybind:CancelCapture() end)
end

-- target "schema" opens the editor in the bag window.
function S.OpenSettings(target)
    if target=="schema" then S.OpenSchema();return end
    if not window then create() end
    if not window:IsShown() then window:Show() end
    refresh()
    UI.FocusDialog(window)
end

UI.RegisterView("inventory-settings",S.GetViewStore,function()
    return UI.CaptureDialog(window)
end,function(state)
    S.OpenSettings();UI.RestoreDialog(window,state)
end)

local events=UI.Frame("Frame")
events:RegisterEvent("UPDATE_BINDINGS");events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent",function(_,name)
    if name=="PLAYER_REGEN_DISABLED" and keybind then keybind:CancelCapture() end
    if name=="UPDATE_BINDINGS" then refresh() end
end)
