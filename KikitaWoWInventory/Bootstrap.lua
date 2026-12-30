local UI = KikitaUI
assert(UI and UI.apiVersion == 1, "KikitaUI API 1 required")
local S = { version = "0.2.0", addon = "KikitaWoWInventory" }
KikitaWoWSort = S
KikitaWoWInventory = S
BINDING_HEADER_KIKITA_WOW = "Kikita WoW"
BINDING_NAME_KIKITA_WOW_SORT = "Сортировать сумки"

function S.Print(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Kikita Inventory:|r " .. message) end
end

function S.Copy(value,seen)
    if type(value) ~= "table" then return value end
    seen=seen or {}
    if seen[value] then return seen[value] end
    local result = {};seen[value]=result
    for key, entry in pairs(value) do result[key] = S.Copy(entry,seen) end
    return result
end

function S.Finite(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end
