local root=arg[1]
assert(loadfile(root.."../tests/ui-fixture.lua"))()
loadLib()
loadAddon()
local S=KikitaWoWSort
S.OpenInventory()
assert(KikitaWoWInventoryWindow:IsShown())
for i=1,8 do
    local b=_G["KikitaWoWInventoryBag0Item"..i]
    assert(b and b:GetID()==i and b:GetParent():GetID()==0)
end
S.CloseInventory();assert(not KikitaWoWInventoryWindow:IsShown())
S.OpenInventory()
local window=KikitaWoWInventoryWindow
local function place(bag,slot) local p=_G["KikitaWoWInventoryBag"..bag.."Item"..slot].point;return p[4],p[5] end
-- Eight slots in eight columns make one row; the ninth column setting changes nothing else.
S.SetColumns(8);assert(select(2,place(0,8))==0)
assert(S.SetColumns(24) and S.GetSettings().columns==24)
assert(not S.SetColumns(25) and S.GetSettings().columns==24)
S.SetColumns(10)
-- The scale setting sizes the cells, never the window.
local sized=S.GetSettings();sized.scale=1.3;assert(S.SaveSettings(sized))
assert(window:GetWidth()==548 and (window.scale or 1)==1,"window width "..window:GetWidth())
sized.scale=1;assert(S.SaveSettings(sized));assert(window:GetWidth()==429)
-- Only the sides stretch: height follows the rows.
assert(window.grips.LEFT and window.grips.RIGHT and not window.grips.TOP and not window.grips.BOTTOMRIGHT)
-- Pins: toggled, exported, kept by an import that does not carry them.
assert(S.TogglePinned("0:2") and S.GetSettings().pinned[1]=="0:2")
local data=S.ExportSettings();assert(data.pinned[1]=="0:2")
data.pinned=nil;data.columns=12
local plan=assert(S.PrepareImport(data,3));assert(plan.apply())
assert(S.GetSettings().columns==12 and S.GetSettings().pinned[1]=="0:2")
assert(plan.rollback() and S.GetSettings().columns==10)
assert(S.TogglePinned("0:2") and #S.GetSettings().pinned==0)
assert(S.Lower("ABC \208\151\208\181\208\187 \208\160\208\129")=="abc \208\183\208\181\208\187 \209\128\208\181")
-- The same window turns into the schema editor and back; settings are a separate small one.
S.OpenSettings("schema");assert(window:IsShown() and KikitaWoWInventorySchema:IsShown() and not _G.KikitaWoWInventorySettings)
-- Both windows stay open; the schema one stretches both ways and its size travels with the settings.
local schema=KikitaWoWInventorySchema
assert(schema.grips.TOP and schema.grips.BOTTOMRIGHT)
S.SaveSchemaSize(900,600);local moved=S.ExportSettings();assert(moved.schemaWindow.width==900)
S.SaveSchemaSize(700,560)
local apply=assert(S.PrepareImport(moved,4));assert(apply.apply() and S.GetSettings().schemaWindow.width==900 and schema:GetWidth()==900)
moved=S.ExportSettings();moved.schemaWindow=nil;assert(S.PrepareImport(moved,4).apply() and S.GetSettings().schemaWindow.height==600)
S.ToggleSchema();assert(not schema:IsShown() and window:IsShown())
-- The paperclip: the game closing windows leaves the bags, the player's own close does not.
assert(S.SetKeepOpen(true) and S.ExportSettings().keepOpen==true)
S.AutoCloseInventory();assert(window:IsShown() and window.kuiKeepOpen)
S.CloseInventory();assert(not window:IsShown());S.OpenInventory()
assert(S.SetKeepOpen(false));S.AutoCloseInventory();assert(not window:IsShown());S.OpenInventory()
S.ShowNotice("done","ok");S.ClearNotice()
S.OpenSettings();assert(_G.KikitaWoWInventorySettings:IsShown())
print("PASS: columns, pins, transfer, schema view")
S.CloseInventory()
print("PASS: unified inventory, real bag/slot IDs, close")
