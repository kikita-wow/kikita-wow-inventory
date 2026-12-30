local S=KikitaWoWSort
local UI=KikitaUI
local window,panels,editor,draft,original,keybind,columns,scale,debug,hint,apply,tab,category,categoryInfo
local bindingSet,chosenAction,selectedTab
local function label(parent,text,x,y)
    local l=UI.Label(parent,text,nil,nil,"GameFontHighlightSmall");l:SetPoint("TOPLEFT",x,y);return l
end
local function btn(parent,text,width,x,y,fn,variant)
    local b=UI.Button(parent,{label=text,width=width,size="sm",variant=variant,onClick=fn})
    b:SetPoint("TOPLEFT",x,y);return b
end
local function update()
    if not draft then return end
    local key=draft.keys[1] or ""
    local occupied=key~="" and GetBindingAction(key) or ""
    if InCombatLockdown() then hint:SetText("Привязки нельзя менять в бою.")
    elseif occupied~="" and occupied~="KIKITA_WOW_SORT" then hint:SetText("Занято: "..occupied..". Применение заменит привязку.")
    else hint:SetText("Текущие клавиши: "..(#original.keys>0 and table.concat(original.keys,", ") or "не назначены")) end
    if S.SettingsEqual(draft,original) then apply:Disable() else apply:Enable() end
end
local function selectTab(name)
    selectedTab=name
    for key,panel in pairs(panels) do if key==name then panel:Show() else panel:Hide() end end
    for key,b in pairs(tab) do if key==name then b:LockHighlight() else b:UnlockHighlight() end end
    if name=="schema" and editor then editor.Refresh() end
end
function S.ResetSettingsDraft()
    if not window or not window:IsShown() then return end
    original=S.GetSettings();draft=S.Copy(original);bindingSet=GetCurrentBindingSet();chosenAction=nil
    keybind:SetValue(draft.keys[1] or "");columns:SetValue(draft.columns);scale:SetValue(draft.scale*100)
    debug:SetChecked(draft.debug);editor.Reset();update()
end
function S.RefreshSettings() if window and window:IsShown() then update() end end
local function create()
    window=UI.Dialog("KikitaWoWInventorySettings","Инвентарь",710,510)
    label(window,"Kikita WoW Inventory · "..S.version,60,-42)
    panels={};tab={}
    local names={{"settings","Настройки"},{"window","Окно сумок"},{"schema","Схема"},{"categories","Категории"}}
    for i,pair in ipairs(names) do
        local name=pair[1]
        local p=UI.Frame("Frame",nil,window);p:SetPoint("TOPLEFT",24,-92);p:SetSize(660,355);p:Hide();panels[name]=p
        tab[name]=btn(window,pair[2],150,24+(i-1)*158,-58,function() selectTab(name) end)
    end
    local settings=panels.settings
    label(settings,"Клавиша сортировки",0,0)
    keybind=UI.Keybind(settings,"",function(key)
        if not draft then return end
        draft.keys=key~="" and {key} or {};chosenAction=key~="" and (GetBindingAction(key) or "") or nil;update()
    end,235);keybind:SetPoint("TOPLEFT",0,-22)
    btn(settings,"Снять",90,244,-22,function() if draft then draft.keys={};chosenAction=nil;keybind:SetValue("");update() end end)
    hint=label(settings,"",0,-62);hint:SetWidth(600);hint:SetJustifyH("LEFT")
    debug=UI.Check(settings,"Записывать диагностику сортировки",false,function(v) if draft then draft.debug=v;update() end end)
    debug:SetPoint("TOPLEFT",0,-103)
    label(settings,"Лог доступен командой /klog. Запись ограничена 400 строками.",0,-135)
    local view=panels.window
    columns=UI.Slider(view,440,"Колонки",8,16,1,10,function(v) if draft then draft.columns=v;editor.Refresh();update() end end)
    columns:SetPoint("TOPLEFT",0,0)
    scale=UI.Slider(view,440,"Масштаб окна, %",70,130,5,100,function(v) if draft then draft.scale=v/100;update() end end)
    scale:SetPoint("TOPLEFT",0,-66)
    label(view,"Колонки определяют ширину окна и сетку редактора схемы.",0,-130)
    editor=S.SchemaEditor.Create(panels.schema,function() return draft end,update)
    local cat=panels.categories
    label(cat,"Категории из аукционного каталога клиента",0,0)
    category=UI.Dropdown(cat,360,"quest",function(value)
        categoryInfo:SetText(S.Categories.Label(value).."\nПравила проверяются сверху вниз. Первое совпадение определяет группу.")
    end,S.Categories.Tree());category:SetPoint("TOPLEFT",0,-24)
    categoryInfo=label(cat,"Выберите категорию для просмотра.",0,-70);categoryInfo:SetWidth(620);categoryInfo:SetJustifyH("LEFT")
    label(cat,"Квестовые определяются по признаку задания, классу и подсказке.",0,-125)
    label(cat,"Редкость и уровень доступны из данных предмета. Проверка пригодности для класса",0,-150)
    label(cat,"не выполняется, поскольку клиент не предоставляет полного надёжного признака.",0,-170)
    apply=UI.Button(window,{label="Применить",width=120,variant="primary",onClick=function()
        if not draft then return end
        if not S.SettingsEqual(S.GetSettings(),original) or GetCurrentBindingSet()~=bindingSet then
            S.Print("Настройки или набор привязок изменились. Откройте окно заново.");return
        end
        local changed=not S.SettingsEqual(draft.keys,original.keys)
        if changed and (InCombatLockdown() or (draft.keys[1] and (GetBindingAction(draft.keys[1]) or "")~=(chosenAction or ""))) then
            S.Print("Привязка изменилась или начался бой. Выберите клавишу заново.");return
        end
        local ok,err
        if changed then
            local plan;plan,err=S.PrepareImport(draft,3)
            if plan then ok,err=plan.apply() end
        else ok,err=S.SaveSettings(draft) end
        if ok then S.ResetSettingsDraft() else S.Print(err or "Не удалось применить настройки.") end
    end});apply:SetPoint("BOTTOMRIGHT",-24,22)
    local export=UI.Button(window,{label="Экспорт",width=105,onClick=function() KikitaSettingsIO.OpenTransfer(false,"bag-sort") end})
    export:SetPoint("BOTTOMLEFT",24,22)
    local import=UI.Button(window,{label="Импорт",width=105,onClick=function() KikitaSettingsIO.OpenTransfer(true,"bag-sort") end})
    import:SetPoint("LEFT",export,"RIGHT",6,0)
    window:HookScript("OnHide",function() keybind:CancelCapture();draft=nil end)
end
function S.OpenSettings(target)
    S.Categories.Build()
    if not window then create() end
    editor.UpdateCatalog();category:SetItems(S.Categories.Tree())
    if window:IsShown() then if target and panels[target] then selectTab(target) end;window:Raise();return end
    S.ResetSettingsDraft()
    -- ResetSettingsDraft requires a visible window.
    window:Show();S.ResetSettingsDraft();selectTab(target and panels[target] and target or selectedTab or "settings");window:Raise()
end
local event=UI.Frame("Frame")
event:RegisterEvent("UPDATE_BINDINGS");event:RegisterEvent("PLAYER_REGEN_DISABLED");event:RegisterEvent("PLAYER_REGEN_ENABLED")
event:SetScript("OnEvent",function(_,name)
    if name=="PLAYER_REGEN_DISABLED" and keybind then keybind:CancelCapture() end
    S.RefreshSettings()
end)
