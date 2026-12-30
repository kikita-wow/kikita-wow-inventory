local S=KikitaWoWSort
local UI=KikitaUI
assert(UI and UI.apiVersion==1,"KikitaUI API 1 required")
local window,keybind,columns,hint,applyButton
local draft,original,bindings,bindingSet,selectedAction
local action="KIKITA_WOW_SORT"

local function currentKeys()
    return {GetBindingKey(action)}
end
local function sameKeys(a,b)
    if #a~=#b then return false end
    for i,key in ipairs(a) do if key~=b[i] then return false end end
    return true
end
local function displayKey(key)
    return GetBindingText(key,"KEY_",1) or key
end
local function refresh()
    if not window or not draft then return end
    local conflict=draft.key~=nil and draft.key~="" and GetBindingAction(draft.key)
    if InCombatLockdown() then
        hint:SetText("Привязки нельзя менять в бою.")
    elseif conflict and conflict~="" and conflict~=action then
        hint:SetText("Занято: "..(GetBindingText(conflict,"BINDING_NAME_") or conflict)..". Применить — заменить.")
    else
        local names={}
        for i,key in ipairs(currentKeys()) do names[i]=displayKey(key) end
        hint:SetText("Текущая привязка: "..(#names>0 and table.concat(names,", ") or "не назначена"))
    end
    local changed=draft.key~=nil or draft.columns~=original.columns
    if changed and (draft.key==nil or not InCombatLockdown()) then applyButton:Enable() else applyButton:Disable() end
end
local function resetDraft()
    if not window then return end
    original=S.GetViewSettings()
    draft={columns=original.columns,scale=original.scale}
    bindings=currentKeys()
    bindingSet=GetCurrentBindingSet()
    selectedAction=nil
    keybind:SetValue(bindings[1] or "")
    columns:SetValue(draft.columns)
    refresh()
end
function S.RefreshSettings() refresh() end

function S.OpenSettings()
    if not window then
        window=UI.Dialog("KikitaWoWSortWindow","Инвентарь",440,302)
        local subtitle=UI.Label(window,"Kikita WoW Inventory · "..S.version,nil,nil,"GameFontHighlightSmall")
        subtitle:SetPoint("TOPLEFT",60,-43)
        local keyLabel=UI.Label(window,"Клавиша сортировки",nil,nil,"GameFontNormal")
        keyLabel:SetPoint("TOPLEFT",24,-78)
        keybind=UI.Keybind(window,"",function(key)
            draft.key=key
            selectedAction=key~="" and (GetBindingAction(key) or "") or nil
            refresh()
        end,220)
        keybind:SetPoint("TOPLEFT",24,-99)
        local clear=UI.Button(window,{label="Снять",width=100,onClick=function()
            if InCombatLockdown() then return end
            draft.key="";selectedAction=nil;keybind:SetValue("");refresh()
        end})
        clear:SetPoint("TOPLEFT",258,-99)
        hint=UI.Label(window,"",nil,nil,"GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT",24,-134);hint:SetWidth(386);hint:SetJustifyH("LEFT")
        columns=UI.Slider(window,386,"Колонки",8,16,1,10,function(value)
            draft.columns=value;refresh()
        end)
        columns:SetPoint("TOPLEFT",24,-174)
        applyButton=UI.Button(window,{label="Применить",width=120,variant="primary",onClick=function()
            if draft.key~=nil and InCombatLockdown() then return end
            local current=S.GetViewSettings()
            if current.columns~=original.columns or current.scale~=original.scale or
                GetCurrentBindingSet()~=bindingSet or not sameKeys(currentKeys(),bindings) or
                (draft.key and draft.key~="" and (GetBindingAction(draft.key) or "")~=selectedAction) then
                S.Print("Настройки или привязки изменились. Откройте окно заново.")
                return
            end
            local ok,reason
            if draft.key~=nil then
                local keys=draft.key~="" and {draft.key} or {}
                local plan
                plan,reason=S.PrepareImport({columns=draft.columns,scale=draft.scale,keys=keys},2)
                if plan then
                    ok,reason=plan.apply()
                    if not ok then plan.rollback() end
                end
            else
                ok,reason=S.SaveViewSettings(draft)
            end
            if ok then resetDraft() else S.Print(reason or "Не удалось сохранить настройки.") end
        end})
        applyButton:SetPoint("BOTTOMRIGHT",-24,22)
        local export=UI.Button(window,{label="Экспорт",width=120,onClick=function() KikitaSettingsIO.OpenTransfer(false,"bag-sort") end})
        export:SetPoint("BOTTOMLEFT",24,22)
        local import=UI.Button(window,{label="Импорт",width=120,onClick=function() KikitaSettingsIO.OpenTransfer(true,"bag-sort") end})
        import:SetPoint("LEFT",export,"RIGHT",8,0)
        window:HookScript("OnHide",function()
            keybind:CancelCapture()
            draft=nil
        end)
    end
    if window:IsShown() then window:Raise();return end
    resetDraft()
    window:Show();window:Raise()
end

local event=UI.Frame("Frame")
event:RegisterEvent("UPDATE_BINDINGS")
event:RegisterEvent("PLAYER_REGEN_DISABLED")
event:RegisterEvent("PLAYER_REGEN_ENABLED")
event:SetScript("OnEvent",function(_,name)
    if name=="PLAYER_REGEN_DISABLED" and keybind then keybind:CancelCapture() end
    refresh()
end)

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
        local ok,reason=S.SaveViewSettings(oldView)
        if window and window:IsShown() then resetDraft() end
        S.RefreshSettings();return ok,reason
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
            local ok,reason=S.SaveViewSettings(newView)
            if ok and window and window:IsShown() then resetDraft() end
            S.RefreshSettings();return ok,reason
        end,rollback=restore}
end
KikitaAddonsRegistry=KikitaAddonsRegistry or {}
KikitaAddonsRegistry["bag-sort"]={addon="KikitaWoWInventory",title="Kikita WoW Inventory",description="Единый инвентарь и сортировка сумок",open=S.OpenSettings,
    settingsVersion=2,exportSettings=S.ExportSettings,prepareImport=S.PrepareImport}
