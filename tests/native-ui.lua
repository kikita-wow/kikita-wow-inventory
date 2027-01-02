local root=arg[1]
assert(loadfile(root.."../tests/ui-fixture.lua"))()
loadLib()
assert(KikitaUI.IsNative())
loadAddon()
local S=KikitaWoWSort
local function openAll() S.OpenInventory();S.OpenSchema();S.OpenSettings() end
openAll()
assert(KikitaWoWInventorySchema:IsShown() and KikitaWoWInventorySettings:IsShown())
local n=#frames
openAll()
assert(#frames==n,"reopen allocated frames")
S.ToggleSchema();assert(not KikitaWoWInventorySchema:IsShown())
S.CloseInventory()
print("PASS: native look opens all windows")
