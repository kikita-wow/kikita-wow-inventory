local S=KikitaWoWSort
local window,binding,run,keyButton,keyHint,applyButton,viewHint
local modifiers={LSHIFT=true,RSHIFT=true,LCTRL=true,RCTRL=true,LALT=true,RALT=true,SHIFT=true,CTRL=true,ALT=true,UNKNOWN=true}
local function stopCapture()
    if not window then return end
    window.capturing=false; window:EnableKeyboard(false); window.capture:Hide()
end
function S.SetKey(key)
    if InCombatLockdown() then return nil,"Привязки нельзя менять в бою." end
    local action="KIKITA_WOW_SORT"
    local old={GetBindingKey(action)}
    if key~="" and not SetBinding(key,action) then return nil,"Эту клавишу назначить нельзя." end
    for _,previous in ipairs(old) do
        if previous~=key and GetBindingAction(previous)==action then SetBinding(previous) end
    end
    SaveBindings(GetCurrentBindingSet())
    return true
end
local function captured(key)
    if key=="ESCAPE" then stopCapture(); S.RefreshSettings(); return end
    if modifiers[key] or key=="ENTER" or key=="NUMPADENTER" or key=="PRINTSCREEN" then return end
    window.newKey=(IsAltKeyDown() and "ALT-" or "")..(IsControlKeyDown() and "CTRL-" or "")..(IsShiftKeyDown() and "SHIFT-" or "")..key
    stopCapture(); S.RefreshSettings()
end
local function label(parent,text,x,y,font)
    local s=parent:CreateFontString(nil,"ARTWORK",font or "GameFontHighlight")
    s:SetPoint("TOPLEFT",x,y); s:SetJustifyH("LEFT"); s:SetText(text)
    return s
end
local function button(parent,text,width,x,y,click)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetWidth(width); b:SetHeight(24); b:SetPoint("TOPLEFT",x,y); b:SetText(text); b:SetScript("OnClick",click)
    return b
end
function S.RefreshSettings()
    if not window then return end
    local keys={GetBindingKey("KIKITA_WOW_SORT")}
    for index,key in ipairs(keys) do keys[index]=GetBindingText(key,"KEY_",1) end
    binding:SetText("Клавиша: "..(#keys>0 and table.concat(keys,", ") or "не назначена"))
    keyButton:SetText(window.capturing and "Нажмите клавишу…" or (window.newKey and (window.newKey=="" and "Не назначена" or GetBindingText(window.newKey,"KEY_",1)) or "Выбрать клавишу"))
    local conflict=window.newKey and window.newKey~="" and GetBindingAction(window.newKey)
    if window.capturing then keyHint:SetText("Нажмите сочетание клавиш. Esc — отмена.")
    elseif conflict and conflict~="" and conflict~="KIKITA_WOW_SORT" then
        keyHint:SetText("|cffffaa00Занято: "..(GetBindingText(conflict,"BINDING_NAME_") or conflict)..". Применить — заменить.|r")
    else keyHint:SetText(window.newKey and "Нажмите «Применить», чтобы сохранить привязку." or "Поддерживаются Ctrl, Alt, Shift и боковые кнопки мыши.") end
    if viewHint and window.view then viewHint:SetText("Колонки: "..window.view.columns.." · Масштаб: "..math.floor(window.view.scale*100+0.5).."%") end
    if (window.newKey~=nil or window.viewDirty) and not window.capturing then applyButton:Enable() else applyButton:Disable() end
    run:SetText(S.IsRunning() and "Остановить" or "Сортировать")
end
function S.OpenSettings()
    if not window then
        local f=CreateFrame("Frame","KikitaWoWSortWindow",UIParent)
        window=f; f:Hide();f:SetWidth(400); f:SetHeight(434); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
        f:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=32,insets={left=11,right=12,top=12,bottom=11}})
        f:SetBackdropColor(0,0,0,1); f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true)
        f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart",f.StartMoving); f:SetScript("OnDragStop",f.StopMovingOrSizing)
        tinsert(UISpecialFrames,"KikitaWoWSortWindow")
        local close=CreateFrame("Button",nil,f,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",-6,-6)
        label(f,"Инвентарь",22,-20,"GameFontNormalLarge")
        label(f,"Kikita WoW Inventory · "..S.version,22,-44,"GameFontHighlightSmall")
        binding=label(f,"",22,-78)
        keyButton=button(f,"Выбрать клавишу",180,22,-102,function()
            if InCombatLockdown() then S.Print("Привязки нельзя менять в бою."); return end
            window.capturing=true; window:EnableKeyboard(true); window.capture:Show(); S.RefreshSettings()
        end)
        button(f,"Снять",72,210,-102,function() window.newKey=""; S.RefreshSettings() end)
        applyButton=button(f,"Применить",94,286,-102,function()
            local old=S.GetViewSettings()
            local ok,reason=S.SaveViewSettings(window.view)
            if ok and window.newKey~=nil then
                ok,reason=S.SetKey(window.newKey)
                if not ok then S.SaveViewSettings(old) end
            end
            if ok then window.newKey=nil;window.viewDirty=nil else S.Print(reason) end
            S.RefreshSettings()
        end)
        keyHint=label(f,"",22,-136,"GameFontHighlightSmall"); keyHint:SetWidth(356); keyHint:SetHeight(32)
        f.capture=CreateFrame("Button",nil,f); f.capture:SetAllPoints(f); f.capture:SetFrameLevel(f:GetFrameLevel()+20)
        f.capture:RegisterForClicks("AnyUp")
        f.capture:SetScript("OnClick",function(_,mouse) captured(({MiddleButton="BUTTON3",Button4="BUTTON4",Button5="BUTTON5"})[mouse] or "ESCAPE") end)
        f.capture:Hide()
        f:SetScript("OnKeyDown",function(_,key) if f.capturing then captured(key) end end)
        f:SetScript("OnHide",function() stopCapture();window.newKey=nil;window.viewDirty=nil;window.view=nil end)
        local hint=label(f,"Обычные предметы — в начале, квестовые — в конце.\nСпециальные сумки сортируются отдельно.\nПовторное нажатие останавливает сортировку.",22,-188,"GameFontHighlightSmall")
        hint:SetWidth(356); hint:SetHeight(48)
        viewHint=label(f,"",22,-248,"GameFontHighlightSmall")
        button(f,"Колонки −",82,22,-274,function() window.view.columns=math.max(8,window.view.columns-1);window.viewDirty=true;S.RefreshSettings() end)
        button(f,"+",34,108,-274,function() window.view.columns=math.min(16,window.view.columns+1);window.viewDirty=true;S.RefreshSettings() end)
        button(f,"Масштаб −",92,190,-274,function() window.view.scale=math.max(.7,window.view.scale-.1);window.viewDirty=true;S.RefreshSettings() end)
        button(f,"+",34,286,-274,function() window.view.scale=math.min(1.3,window.view.scale+.1);window.viewDirty=true;S.RefreshSettings() end)
        run=button(f,"Сортировать",164,22,-342,S.Start)
        button(f,"Закрыть",164,210,-342,function() f:Hide() end)
        button(f,"Экспорт",164,22,-380,function() KikitaSettingsIO.OpenTransfer(false,"bag-sort") end)
        button(f,"Импорт",164,210,-380,function() KikitaSettingsIO.OpenTransfer(true,"bag-sort") end)
        f:SetScript("OnShow",S.RefreshSettings)
    end
    if window:IsShown() then window:Raise();return end
    window.newKey=nil;window.viewDirty=nil;window.view=S.GetViewSettings(); stopCapture(); S.RefreshSettings(); window:Show(); window:Raise()
end
local event=CreateFrame("Frame")
event:RegisterEvent("UPDATE_BINDINGS")
event:RegisterEvent("PLAYER_REGEN_DISABLED")
event:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_REGEN_DISABLED" then stopCapture() end
    S.RefreshSettings()
end)
function S.ExportSettings()
    local data=S.GetViewSettings();data.keys={GetBindingKey("KIKITA_WOW_SORT")};return data
end
function S.PrepareImport(data,schema)
    if schema~=1 and schema~=2 then return nil,"Неподдерживаемая схема Inventory: "..tostring(schema) end
    if type(data)~="table" or type(data.keys)~="table" or (KikitaSettingsJSON and data.keys==KikitaSettingsJSON.null) then return nil,"Sort: ожидается список клавиш" end
    local keys,unique,count={}, {},0
    for index,key in pairs(data.keys) do
        if type(index)~="number" or index%1~=0 or index<1 or index>2 or type(key)~="string" or #key<1 or #key>64 or key:find('[%z\1-\31]') then return nil,"Sort: неверная привязка" end
        if unique[key] then return nil,"Sort: повторяющаяся клавиша" end
        unique[key]=true;keys[index]=key;count=count+1
    end
    if count~=#keys then return nil,"Sort: разреженный список клавиш" end
    local oldView=S.GetViewSettings()
    local newView,viewError=S.ValidateView(schema==1 and oldView or data)
    if not newView then return nil,viewError end
    if not S.CanSaveInventorySettings() then return nil,"Сохранённая схема Inventory новее текущей версии." end
    local action="KIKITA_WOW_SORT"
    local old={GetBindingKey(action)}
    local bindingSet=GetCurrentBindingSet()
    local previous,conflicts={},{}
    for _,key in ipairs(old) do previous[key]=GetBindingAction(key) or "" end
    for _,key in ipairs(keys) do
        local occupied=GetBindingAction(key) or ""
        previous[key]=occupied
        if occupied~="" and occupied~=action then conflicts[#conflicts+1]=key.." ("..occupied..")" end
    end
    local function restore()
        if InCombatLockdown() or GetCurrentBindingSet()~=bindingSet then return nil,"Нельзя восстановить набор привязок" end
        for key,command in pairs(previous) do
            if not SetBinding(key,command~="" and command or nil) then return nil,"Не удалось восстановить "..key end
        end
        SaveBindings(bindingSet)
        local ok,reason=S.SaveViewSettings(oldView);S.RefreshSettings();return ok,reason
    end
    return {summary="Inventory: "..newView.columns.." колонок; "..(#keys>0 and table.concat(keys,", ") or "без клавиши")..(#conflicts>0 and (". Заменит: "..table.concat(conflicts,", ")) or ""),
        apply=function()
            if InCombatLockdown() or GetCurrentBindingSet()~=bindingSet then return nil,"Набор привязок изменился или начался бой" end
            local current=S.GetViewSettings()
            if current.columns~=oldView.columns or current.scale~=oldView.scale then return nil,"Настройки Inventory изменились после проверки." end
            for key,command in pairs(previous) do if (GetBindingAction(key) or "")~=command then return nil,"Привязка изменилась после проверки: "..key end end
            for _,key in ipairs(old) do if not SetBinding(key) then return nil,"Не удалось снять "..key end end
            for _,key in ipairs(keys) do if not SetBinding(key,action) then return nil,"Не удалось назначить "..key end end
            SaveBindings(bindingSet)
            local ok,reason=S.SaveViewSettings(newView);S.RefreshSettings();return ok,reason
        end,rollback=restore}
end
KikitaAddonsRegistry=KikitaAddonsRegistry or {}
KikitaAddonsRegistry["bag-sort"]={addon="KikitaWoWInventory",title="Kikita WoW Inventory",description="Единый инвентарь и сортировка сумок",open=S.OpenSettings,
    settingsVersion=2,exportSettings=S.ExportSettings,prepareImport=S.PrepareImport}
