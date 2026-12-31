local S=KikitaWoWSort
local active=S.Schema.Default(40)
local readOnly=false
local points={TOPLEFT=true,TOP=true,TOPRIGHT=true,LEFT=true,CENTER=true,RIGHT=true,BOTTOMLEFT=true,BOTTOM=true,BOTTOMRIGHT=true}
local function position(p)
    if type(p)=="table" and points[p.point] and points[p.relativePoint] and S.Finite(p.x) and S.Finite(p.y) then
        return {point=p.point,relativePoint=p.relativePoint,x=p.x,y=p.y}
    end
end
function S.LoadInventorySettings()
    local db=KikitaWoWInventoryDB
    if db==nil then return end
    if type(db)~="table" or (db.schema~=nil and db.schema~=1 and db.schema~=2 and db.schema~=3) then
        readOnly=true;S.Print("Неизвестная схема настроек. Исходные данные сохранены.");return
    end
    local candidate
    if not db.schema or db.schema<3 then
        candidate=S.Schema.Default(40,db.columns or 10,db.scale or 1)
    else candidate={columns=db.columns,scale=db.scale,debug=db.debug,keys={},slots=db.slots} end
    local valid,err=S.Schema.Validate(candidate)
    if not valid then readOnly=true;S.Print("Настройки сохранены без изменений. "..err);return end
    active=valid
end
function S.CanSaveInventorySettings() return not readOnly end
function S.GetViewStore()
    if readOnly then return nil end
    if not KikitaWoWInventoryDB then S.SaveSettings(S.GetSettings()) end
    return KikitaWoWInventoryDB
end
function S.GetSettings()
    local result=S.Copy(active)
    result.keys={GetBindingKey("KIKITA_WOW_SORT")}
    return result
end
function S.SaveSettings(data)
    if readOnly then return nil,"Исходные настройки доступны только для чтения." end
    local valid,err=S.Schema.Validate(data);if not valid then return nil,err end
    if S.IsRunning and S.IsRunning() then S.Stop("Сортировка остановлена: настройки изменились.") end
    local p=KikitaWoWInventoryDB and position(KikitaWoWInventoryDB.position)
    active=valid
    local db=S.Copy(valid);db.keys=nil;db.schema=3;db.position=p
    KikitaWoWInventoryDB=db
    if S.RefreshInventory then S.RefreshInventory() end
    return true
end
function S.GetPosition() return not readOnly and KikitaWoWInventoryDB and position(KikitaWoWInventoryDB.position) end
function S.SavePosition(p)
    p=position(p)
    if not p or readOnly then return end
    if not KikitaWoWInventoryDB then S.SaveSettings(S.GetSettings()) end
    KikitaWoWInventoryDB.position=p
end
function S.GetViewSettings() return {columns=active.columns,scale=active.scale} end
function S.CaptureSettings() return {active=S.Copy(active),db=S.Copy(KikitaWoWInventoryDB)} end
function S.RestoreSettings(saved)
    active=S.Copy(saved.active);KikitaWoWInventoryDB=S.Copy(saved.db)
    if S.RefreshInventory then S.RefreshInventory() end
end
