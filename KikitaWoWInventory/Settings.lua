local S=KikitaWoWSort
local UI=KikitaUI
local window,settings,schema,editor,tabs,draft,keybind,columns,scale,hint
local selected="settings"
local confirm
local function label(parent,text,x,y,role)
    local l=UI.Label(parent,text,12,role,"GameFontHighlightSmall")
    l:SetPoint("TOPLEFT",x,y)
    return l
end
local function save()
    if not draft then return false end
    local ok,reason=S.SaveSettings(draft)
    if not ok then S.Print(reason or "Не удалось сохранить настройки.");draft=S.GetSettings();return false end
    return true
end
local function refresh()
    if not window or not window:IsShown() then return end
    draft=S.GetSettings()
    if keybind:GetValue()~=(draft.keys[1] or "") then keybind:SetValue(draft.keys[1] or "") end
    columns:SetValue(draft.columns);scale:SetValue(math.floor(draft.scale*100+0.5))
    hint:SetText("Текущие клавиши: "..(#draft.keys>0 and table.concat(draft.keys,", ") or "не назначены"))
    if editor then editor.Refresh() end
end
function S.ResetSettingsDraft() refresh() end
function S.RefreshSettings() refresh() end
local function bind(key)
    local function apply()
        if InCombatLockdown() then S.Print("Привязки нельзя менять в бою.");return end
        local data=S.GetSettings()
        data.keys=key~="" and {key} or {}
        local plan,reason=S.PrepareImport(data,3)
        if not plan then S.Print(reason);return end
        local ok,err=plan.apply()
        if not ok then S.Print(err or "Не удалось назначить клавишу.") end
        refresh()
    end
    local action=key~="" and (GetBindingAction(key) or "") or ""
    if action~="" and action~="KIKITA_WOW_SORT" then
        if not confirm then
            confirm=UI.Dialog("KikitaInventoryBindingConfirm","Занятая клавиша",360,170)
            confirm.message=label(confirm,"",16,-62)
            confirm.message:SetWidth(328);confirm.message:SetJustifyH("LEFT")
            confirm.yes=UI.Button(confirm,{label="Заменить",width=150,variant="primary",onClick=function()
                confirm:Hide()
                if InCombatLockdown() or (GetBindingAction(confirm.key) or "")~=confirm.action then
                    S.Print("Привязка изменилась. Выберите клавишу заново.");refresh();return
                end
                confirm.apply()
            end})
            confirm.yes:SetPoint("BOTTOMRIGHT",-16,16)
        end
        confirm.key=key;confirm.action=action;confirm.apply=apply
        confirm.message:SetText(key.." занята: "..action..". Заменить привязку?")
        confirm:Show();UI.FocusDialog(confirm)
        keybind:SetValue(draft.keys[1] or "")
    else apply() end
end
local function selectTab(name)
    selected=name
    local isSchema=name=="schema"
    window:SetSize(isSchema and 680 or 392,isSchema and math.min(650,math.max(300,UIParent:GetHeight()-32)) or 380)
    if isSchema then schema:SetHeight(math.max(100,window:GetHeight()-167)) end
    if isSchema then settings:Hide();schema:Show();editor.Refresh()
    else schema:Hide();settings:Show() end
    tabs:SetValue(name)
end
local function create()
    window=UI.Dialog("KikitaWoWInventorySettings","Инвентарь",392,380,"Kikita WoW Inventory — 0.3.1")
    tabs=UI.Segmented(window,{{"settings","Настройки"},{"schema","Схема сортировки"}},selected,selectTab,360)
    tabs:SetPoint("TOPLEFT",16,-66)
    settings=UI.Frame("Frame",nil,window);settings:SetPoint("TOPLEFT",16,-112);settings:SetSize(360,142)
    label(settings,"Клавиша сортировки",0,0)
    keybind=UI.Keybind(settings,"",bind,240);keybind:SetPoint("TOPLEFT",0,-20)
    local clear=UI.Button(settings,{label="Снять",width=110,onClick=function() bind("") end})
    clear:SetPoint("LEFT",keybind,"RIGHT",8,0)
    hint=label(settings,"",0,-58,"textMuted")
    columns=UI.Slider(settings,360,"Колонки",8,16,1,10,function(v)
        if draft then draft.columns=v;save() end
    end)
    columns:SetPoint("TOPLEFT",0,-80)
    scale=UI.Slider(settings,360,"Масштаб, %",70,130,5,100,function(v)
        if draft then draft.scale=v/100;save() end
    end)
    scale:SetPoint("TOPLEFT",0,-132)
    schema=UI.Frame("Frame",nil,window);schema:SetPoint("TOPLEFT",16,-112);schema:SetSize(648,440)
    editor=S.SchemaEditor.Create(schema,function() return draft end,function()
        if not save() then editor.Refresh() end
    end)
    local divider=window:CreateTexture(nil,"ARTWORK")
    divider:SetHeight(1);divider:SetPoint("BOTTOMLEFT",16,55);divider:SetPoint("BOTTOMRIGHT",-16,55)
        UI.OnTheme(divider,UI.DividerPaint or function() UI.SetSolid(divider,UI.Pal().bdSubtle) end)
    local ex=UI.Button(window,{label="Экспорт",width=176,onClick=function() KikitaSettingsIO.OpenTransfer(false,"bag-sort") end})
    ex:SetPoint("BOTTOMLEFT",16,12)
    local im=UI.Button(window,{label="Импорт",width=176,onClick=function() KikitaSettingsIO.OpenTransfer(true,"bag-sort") end})
    im:SetPoint("BOTTOMRIGHT",-16,12)
    window:HookScript("OnHide",function()
        keybind:CancelCapture();draft=nil
        if confirm then confirm:Hide() end
    end)
end
function S.OpenSettings(target)
    S.Categories.Build()
    if not window then create() end
    editor.UpdateCatalog()
    if not window:IsShown() then window:Show();refresh() end
    selectTab(target=="schema" and "schema" or target=="settings" and "settings" or selected)
    UI.FocusDialog(window)
end
UI.RegisterView("inventory-settings",S.GetViewStore,function()
    local pos=UI.CaptureDialog(window)
    if pos then pos.tab=selected;if editor and selected=="schema" then pos.scroll=editor.GetScroll() end end
    return pos
end,function(state)
    S.OpenSettings(state.tab);UI.RestoreDialog(window,state)
    if state.scroll and editor then editor.SetScroll(state.scroll) end
end)
local event=UI.Frame("Frame")
event:RegisterEvent("UPDATE_BINDINGS");event:RegisterEvent("PLAYER_REGEN_DISABLED");event:RegisterEvent("PLAYER_REGEN_ENABLED")
event:SetScript("OnEvent",function(_,name)
    if name=="PLAYER_REGEN_DISABLED" and keybind then keybind:CancelCapture();if confirm then confirm:Hide() end end
    if name=="UPDATE_BINDINGS" then refresh() end
end)
