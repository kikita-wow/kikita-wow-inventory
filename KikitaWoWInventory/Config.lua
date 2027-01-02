local S=KikitaWoWSort
local L=S.L
local active=S.Schema.Default()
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
    if type(db)~="table" or (db.schema~=nil and db.schema~=1 and db.schema~=2 and db.schema~=3 and db.schema~=4) then
        readOnly=true;S.Print(L("settings.unknownSchema"));return
    end
    local candidate
    if not db.schema or db.schema<3 then
        candidate=S.Schema.Default(nil,db.columns or 10,db.scale or 1)
    else candidate={columns=db.columns,scale=db.scale,debug=db.debug,keys={},slots=db.slots,pinned=db.pinned,schemaWindow=db.schemaWindow,keepOpen=db.keepOpen} end
    local valid,err=S.Schema.Validate(candidate)
    if not valid then readOnly=true;S.Print(L("settings.kept",err));return end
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
    if readOnly then return nil,L("settings.readOnly") end
    local valid,err=S.Schema.Validate(data);if not valid then return nil,err end
    if S.IsRunning and S.IsRunning() then S.Stop(L("stop.settings")) end
    local p=KikitaWoWInventoryDB and position(KikitaWoWInventoryDB.position)
    local sp=KikitaWoWInventoryDB and position(KikitaWoWInventoryDB.schemaPosition)
    active=valid
    local db=S.Copy(valid);db.keys=nil;db.schema=4;db.position=p;db.schemaPosition=sp
    KikitaWoWInventoryDB=db
    if S.RefreshInventory then S.RefreshInventory() end
    if S.RefreshSchema then S.RefreshSchema() end
    return true
end
function S.GetPosition() return not readOnly and KikitaWoWInventoryDB and position(KikitaWoWInventoryDB.position) end
function S.SavePosition(p)
    p=position(p)
    if not p or readOnly then return end
    if not KikitaWoWInventoryDB then S.SaveSettings(S.GetSettings()) end
    KikitaWoWInventoryDB.position=p
end
function S.GetSchemaPosition() return not readOnly and KikitaWoWInventoryDB and position(KikitaWoWInventoryDB.schemaPosition) end
function S.SaveSchemaPosition(p)
    p=position(p)
    if not p or readOnly then return end
    if not KikitaWoWInventoryDB then S.SaveSettings(S.GetSettings()) end
    KikitaWoWInventoryDB.schemaPosition=p
end
function S.GetViewSettings()
    local pinned={}
    for _,key in ipairs(active.pinned) do pinned[key]=true end
    return {columns=active.columns,scale=active.scale,pinned=pinned,keepOpen=active.keepOpen and true or false}
end
function S.SetColumns(columns)
    if columns==active.columns then return true end
    local data=S.GetSettings();data.columns=columns
    return S.SaveSettings(data)
end
-- The paperclip: the window stays until the player closes it.
function S.SetKeepOpen(keep)
    local data=S.GetSettings();data.keepOpen=keep and true or false
    return S.SaveSettings(data)
end
-- The stretched size of the schema window. Saving it does not disturb a sort.
function S.SaveSchemaSize(width,height)
    if readOnly then return end
    if not KikitaWoWInventoryDB then S.SaveSettings(S.GetSettings()) end
    active.schemaWindow={width=width,height=height}
    KikitaWoWInventoryDB.schemaWindow={width=width,height=height}
end
function S.GetSchemaSize() return active.schemaWindow and S.Copy(active.schemaWindow) end
-- A pinned cell is a real place in a bag ("bag:slot"): sorting leaves it alone.
function S.TogglePinned(key)
    local data=S.GetSettings()
    local kept,found={},false
    for _,value in ipairs(data.pinned) do
        if value==key then found=true else kept[#kept+1]=value end
    end
    if not found then kept[#kept+1]=key end
    data.pinned=kept
    return S.SaveSettings(data)
end
function S.CaptureSettings() return {active=S.Copy(active),db=S.Copy(KikitaWoWInventoryDB)} end
function S.RestoreSettings(saved)
    active=S.Copy(saved.active);KikitaWoWInventoryDB=S.Copy(saved.db)
    if S.RefreshInventory then S.RefreshInventory() end
    if S.RefreshSchema then S.RefreshSchema(true) end
end
