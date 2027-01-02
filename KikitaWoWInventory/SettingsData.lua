local S=KikitaWoWSort
local L=S.L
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
    if version~=1 and version~=2 and version~=3 and version~=4 then return nil,L("import.version") end
    if type(data)~="table" or type(data.keys)~="table" then return nil,L("import.keys") end
    if not S.CanSaveInventorySettings() then return nil,L("import.locked") end
    local old=S.GetSettings()
    local candidate
    -- What the imported data means: a field it does not have keeps the current value.
    local function full()
        local result=S.Copy(data)
        if result.pinned==nil then result.pinned=S.Copy(old.pinned) end
        if result.keepOpen==nil then result.keepOpen=old.keepOpen end
        if result.schemaWindow==nil then result.schemaWindow=S.Copy(old.schemaWindow) end
        return result
    end
    if version>=3 then candidate=full()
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
        if InCombatLockdown() or GetCurrentBindingSet()~=set then return nil,L("import.restoreSet") end
        local ok=true
        for key,command in pairs(previous) do if not SetBinding(key,command~="" and command or nil) then ok=false end end
        SaveBindings(set)
        S.RestoreSettings(saved)
        if S.ResetSettingsDraft then S.ResetSettingsDraft() end
        if not ok then return nil,L("import.restoreKeys") end
        return true
    end
    return {
        summary="Inventory: "..L("count.columns",new.columns)..", "..L("count.slots",#new.slots)..". "..(#conflicts>0 and L("import.replaces",table.concat(conflicts,", ")) or L("import.noConflicts")),
        apply=function()
            if InCombatLockdown() or GetCurrentBindingSet()~=set then return nil,L("import.combat") end
            if version>=3 and not same(full(),new) or version<3 and (not same(data.keys,new.keys) or (version==2 and (data.columns~=new.columns or data.scale~=new.scale))) then
                return nil,L("import.dataChanged")
            end
            if not same(S.GetSettings(),old) then return nil,L("import.stale") end
            for key,command in pairs(previous) do if (GetBindingAction(key) or "")~=command then return nil,L("import.bindingChanged",key) end end
            applied=true
            local function commit()
            for _,key in ipairs(old.keys) do
                if not SetBinding(key) then return nil,L("import.unbindFailed",key) end
            end
            for _,key in ipairs(new.keys) do
                if not SetBinding(key,action) then return nil,L("import.bindFailed",key) end
            end
            SaveBindings(set)
            local ok,reason=S.SaveSettings(new)
            if not ok then return nil,reason end
            applied=true
            if S.RefreshSchema then S.RefreshSchema(true) end
            if S.ResetSettingsDraft then S.ResetSettingsDraft() end
            return true
            end
            local call,ok,reason=pcall(commit)
            if not call or not ok then
                local restoreCall,restored,restoreError=pcall(restore)
                applied=not (restoreCall and restored)
                local message=not call and L("import.errorDetail",tostring(ok)) or (reason or L("import.error"))
                if applied then message=message.." "..L("import.rollback",tostring(restoreError or restored)) end
                return nil,message
            end
            return true
        end,
        rollback=function() if not applied then return true end;local ok,reason=restore();if ok then applied=false end;return ok,reason end
    }
end
KikitaAddonsRegistry=KikitaAddonsRegistry or {}
KikitaAddonsRegistry["bag-sort"]={addon="KikitaWoWInventory",title="Kikita WoW Inventory",description=L("addon.description"),
    open=S.OpenSettings and function() S.OpenSettings() end or function() S.OpenSettings() end,
    settingsVersion=4,exportSettings=S.ExportSettings,prepareImport=S.PrepareImport}
