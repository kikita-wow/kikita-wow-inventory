local root=arg[1]
assert(loadfile(root.."../tests/ui-fixture.lua"))()
assert(loadfile(root.."Lib/UI.lua"))("KikitaWoWInventory")
loadAddon()
local S=KikitaWoWSort
S.OpenSettings("schema")
local function tile(index)
    for _,f in ipairs(frames) do if f.index==index and f.code then return f end end
end
local area
for _,f in ipairs(frames) do if f.scroll and f.SetContent then area=f.scroll;break end end
assert(area and tile(1) and tile(2) and tile(3))
local target=tile(3)
function MouseIsOver(f) return f==target or f==area end
local first=tile(1)
first.scripts.OnDragStart(first)
first.scripts.OnDragStop(first)
assert(S.GetSettings().slots[3].kind=="other","Other must be movable")
target=tile(2)
local quest=tile(2)
quest.remove.scripts.OnClick(quest.remove)
assert(S.GetSettings().slots[2].kind=="empty","Rule must clear live")
local old=S.GetSettings()
tile(3).remove.scripts.OnClick(tile(3).remove)
assert(S.GetSettings().slots[3].kind=="other","Other cannot be cleared")
first=tile(3)
first.scripts.OnDragStart(first)
KikitaWoWInventorySettings:Hide()
first.scripts.OnDragStop(first)
assert(S.GetSettings().slots[3].kind=="other","Hide cancels drag")
print("PASS: schema editor live changes, movable Other, protected Other, hide cancels drag")
