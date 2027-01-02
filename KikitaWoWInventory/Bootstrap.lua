local _, ns = ...
local L = ns and ns.L or function(key) return key end
local UI = KikitaUI
assert(UI and UI.apiVersion == 1, "KikitaUI API 1 required")
local S = { version = "1.0.0", addon = "KikitaWoWInventory" }
KikitaWoWSort = S
KikitaWoWInventory = S
S.L = L
S.game = ns and ns.game or {}
BINDING_HEADER_KIKITA_WOW = "Kikita WoW"
BINDING_NAME_KIKITA_WOW_SORT = L("binding.sort")

function S.Print(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Kikita Inventory:|r " .. message) end
end

-- Chat line, and the same words inside the bag window when it is open.
-- kind: "ok", "warn" or "danger".
function S.Notify(message,kind)
    S.Print(message)
    if S.ShowNotice then S.ShowNotice(message,kind) end
end

-- string.lower does not know UTF-8: Cyrillic is lowered by its bytes.
function S.Lower(text)
    -- Latin by hand too: a locale-aware lower() can spoil UTF-8 bytes.
    text=tostring(text or ""):gsub("[A-Z]",function(c) return string.char(c:byte()+32) end)
    text=text:gsub("\208([\144-\175])",function(c)
        local n=c:byte()
        if n<160 then return "\208"..string.char(n+32) end
        return "\209"..string.char(n-32)
    end)
    return (text:gsub("\208\129","\208\181"):gsub("\209\145","\208\181"))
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
