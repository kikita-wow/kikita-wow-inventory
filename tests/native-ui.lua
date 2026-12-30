local root=arg[1]
assert(loadfile(root.."../tests/ui-fixture.lua"))()
assert(loadfile(root.."Lib/UI.lua"))("KikitaWoWInventory")
assert(KikitaUI.IsNative())
for _,theme in ipairs({"blizzard","dark","light"}) do
    KikitaUI.State.theme=theme
    loadAddon()
    KikitaWoWSort.OpenSettings("schema")
    assert(KikitaWoWInventorySettings:IsShown())
    local n=#frames
    KikitaWoWSort.OpenSettings()
    assert(#frames==n,"reopen allocated frames")
    KikitaWoWInventorySettings:Hide()
    KikitaWoWSort.OpenSettings("categories")
    assert(KikitaWoWInventorySettings:IsShown())
    KikitaWoWInventorySettings:Hide()
end
print("PASS: native fallback and three themes, settings tabs, reuse")
