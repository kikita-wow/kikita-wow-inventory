local S=KikitaWoWSort
local action="KIKITA_WOW_SORT"
local function same(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
S.SettingsEqual=same
function S.ExportSettings() return S.GetSettings() end
function S.PrepareImport(data,version)
    if version~=1 and version~=2 and version~=3 then return nil,"Неподдерживаемая схема Inventory." end
    if type(data)~="table" or type(data.keys)~="table" then return nil,"Ожидается список клавиш." end
    if not S.CanSaveInventorySettings() then return nil,"Сохранённая схема недоступна для изменения." end
    local old=S.GetSettings()
    local candidate
    if version==3 then candidate=data
    else
        candidate=S.Copy(old);candidate.keys=S.Copy(data.keys)
        if version==2 then candidate.columns=data.columns;candidate.scale=data.scale end
    end
    local new,err=S.Schema.Validate(candidate);if not new then return nil,err end
    local saved=S.CaptureSettings()
    local set=GetCurrentBindingSet()
    local previous,conflicts={},{}
    for _,key in ipairs(old.keys) do previous[key]=GetBindingAction(key) or "" end
    for _,key in ipairs(new.keys) do
        local command=GetBindingAction(key) or "";previous[key]=command
        if command~="" and command~=action then conflicts[#conflicts+1]=key.." ("..command..")" end
    end
    local applied=false
    local function restore()
        if InCombatLockdown() or GetCurrentBindingSet()~=set then return nil,"Нельзя восстановить набор привязок." end
        local ok=true
        for key,command in pairs(previous) do if not SetBinding(key,command~="" and command or nil) then ok=false end end
        SaveBindings(set)
        S.RestoreSettings(saved)
        if S.ResetSettingsDraft then S.ResetSettingsDraft() end
        if not ok then return nil,"Не все привязки удалось восстановить." end
        return true
    end
    return {
        summary="Inventory · "..new.columns.." колонок, "..#new.slots.." ячеек. "..(#conflicts>0 and ("Заменит: "..table.concat(conflicts,", ")) or "Конфликтов клавиш нет."),
        apply=function()
            if InCombatLockdown() or GetCurrentBindingSet()~=set then return nil,"Начался бой или изменился набор привязок." end
            if version==3 and not same(data,new) or version<3 and (not same(data.keys,new.keys) or (version==2 and (data.columns~=new.columns or data.scale~=new.scale))) then
                return nil,"Импортируемые данные изменились после проверки."
            end
            if not same(S.GetSettings(),old) then return nil,"Настройки изменились после проверки." end
            for key,command in pairs(previous) do if (GetBindingAction(key) or "")~=command then return nil,"Привязка изменилась: "..key end end
            applied=true
            local function commit()
            for _,key in ipairs(old.keys) do
                if not SetBinding(key) then return nil,"Не удалось снять "..key end
            end
            for _,key in ipairs(new.keys) do
                if not SetBinding(key,action) then return nil,"Не удалось назначить "..key end
            end
            SaveBindings(set)
            local ok,reason=S.SaveSettings(new)
            if not ok then return nil,reason end
            applied=true
            if S.ResetSettingsDraft then S.ResetSettingsDraft() end
            return true
            end
            local call,ok,reason=pcall(commit)
            if not call or not ok then
                local restoreCall,restored,restoreError=pcall(restore)
                applied=not (restoreCall and restored)
                local message=not call and ("Ошибка применения: "..tostring(ok)) or (reason or "Ошибка применения.")
                if applied then message=message.." Ошибка отката: "..tostring(restoreError or restored) end
                return nil,message
            end
            return true
        end,
        rollback=function() if not applied then return true end;local ok,reason=restore();if ok then applied=false end;return ok,reason end
    }
end
KikitaAddonsRegistry=KikitaAddonsRegistry or {}
KikitaAddonsRegistry["bag-sort"]={addon="KikitaWoWInventory",title="Kikita WoW Inventory",description="Единые сумки и сортировка по схеме",
    open=S.OpenSettings and function() S.OpenSettings() end or function() S.OpenSettings() end,
    settingsVersion=3,exportSettings=S.ExportSettings,prepareImport=S.PrepareImport}
