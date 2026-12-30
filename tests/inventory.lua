local root=arg[1]
assert(loadfile(root.."../tests/ui-fixture.lua"))()
assert(loadfile(root.."Lib/UI.lua"))("KikitaWoWInventory")
loadAddon()
local S=KikitaWoWSort
S.OpenInventory()
assert(KikitaWoWInventoryWindow:IsShown())
for i=1,8 do
    local b=_G["KikitaWoWInventoryBag0Item"..i]
    assert(b and b:GetID()==i and b:GetParent():GetID()==0)
end
S.CloseInventory();assert(not KikitaWoWInventoryWindow:IsShown())
print("PASS: unified inventory, real bag/slot IDs, close")
