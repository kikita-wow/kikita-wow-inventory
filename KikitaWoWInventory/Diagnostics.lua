local S=KikitaWoWSort
local L=S.L
local D={entries={}};S.Diagnostics=D
function D.Add(message)
    if not S.GetSettings().debug then return end
    D.entries[#D.entries+1]=tostring(message)
    if #D.entries>400 then table.remove(D.entries,1) end
end
function D.Begin(schema,snapshot)
    D.entries={}
    if not schema.debug then return end
    D.Add("=== "..L("log.schema").." ===")
    for i,slot in ipairs(schema.slots) do
        if slot.kind~="empty" then
            D.Add(i.." "..slot.kind.." "..(slot.category and S.Categories.Value(slot.category,slot.rarity) or "").." "..(slot.sort or "").." stack="..tostring(slot.stack))
        end
    end
    D.Snapshot(L("log.before"),snapshot)
end
function D.Snapshot(title,snapshot)
    D.Add("=== "..title.." ===")
    for _,slot in ipairs(snapshot.slots) do
        if slot.item then D.Add(slot.bag..":"..slot.slot.." "..slot.item.link.." x"..slot.item.count) end
    end
end
local window,area
function D.Open()
    if not window then
        window=KikitaUI.Dialog("KikitaInventoryLog",L("log.title"),560,380)
        area=KikitaUI.TextArea(window,510,275,275,"")
        area:SetPoint("TOPLEFT",24,-55)
    end
    area.editBox:SetText(table.concat(D.entries,"\n"))
    window:Show();KikitaUI.FocusDialog(window);area.editBox:SetFocus();area.editBox:HighlightText()
end
KikitaUI.RegisterView("inventory-log",S.GetViewStore,function()
    return KikitaUI.CaptureDialog(window)
end,function(state)
    D.Open();KikitaUI.RestoreDialog(window,state)
end)
SLASH_KIKITAINVENTORYLOG1="/klog"
SlashCmdList.KIKITAINVENTORYLOG=D.Open
