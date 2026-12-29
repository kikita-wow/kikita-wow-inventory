local S=KikitaWoWSort
local defaults={columns=10,scale=1}
local view={columns=defaults.columns,scale=defaults.scale}
local futureDB=false

local function finite(n) return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge end
function S.ValidateView(data)
    if type(data)~="table" then return nil,"Ожидаются настройки инвентаря." end
    if not finite(data.columns) or data.columns%1~=0 or data.columns<8 or data.columns>16 then
        return nil,"Число колонок должно быть от 8 до 16."
    end
    if not finite(data.scale) or data.scale<0.7 or data.scale>1.3 then return nil,"Масштаб должен быть от 70 до 130%." end
    return {columns=data.columns,scale=data.scale}
end
function S.GetViewSettings() return {columns=view.columns,scale=view.scale} end
function S.SaveViewSettings(data)
    local valid,reason=S.ValidateView(data)
    if not valid then return nil,reason end
    if futureDB then return nil,"Настройки созданы более новой версией Inventory. Обновите аддон." end
    view=valid
    KikitaWoWInventoryDB=KikitaWoWInventoryDB or {schema=1}
    KikitaWoWInventoryDB.schema=1
    KikitaWoWInventoryDB.columns=view.columns;KikitaWoWInventoryDB.scale=view.scale
    if S.RefreshInventory then S.RefreshInventory() end
    return true
end
function S.LoadInventorySettings()
    local db=KikitaWoWInventoryDB
    if db and type(db)~="table" then futureDB=true;S.Print("Повреждены настройки Inventory; используются временные значения.");return end
    if db and db.schema~=nil and db.schema~=1 then futureDB=true;S.Print("Неизвестная схема настроек Inventory; исходные данные сохранены.");return end
    if db then view=S.ValidateView({columns=db.columns or defaults.columns,scale=db.scale or defaults.scale}) or view end
end

function S.CanSaveInventorySettings() return not futureDB end
