-- The bag grid: the game's own item buttons with the kit's look, search and pins.
local UI=KikitaUI
local S=KikitaWoWSort
local L=S.L
local B={};S.Bags=B
local CELL,STEP=37,40
B.Cell,B.Step=CELL,STEP

-- Each item keeps its real (bag, slot) identity. The template provides native
-- use and equip, links, stack splitting, dragging, repair and merchant behaviour.
-- Only hooks are added: replacing a script would block using items.
local function stopSort()
    if S.IsRunning() then S.Stop(L("stop.manual"),"warn") end
end

function B.Create(parent)
    local frame=UI.Frame("Frame",nil,parent)
    local groups,buttons,pins={},{},{}
    local total,waiting=0,false

    local function itemButton(bag,slot)
        local group=groups[bag]
        if not group then
            group=UI.Frame("Frame",nil,frame);group:SetID(bag);group:SetAllPoints(frame);groups[bag]=group
        end
        local key=bag..":"..slot
        local b=buttons[key]
        if not b then
            b=UI.Frame("Button","KikitaWoWInventoryBag"..bag.."Item"..slot,group,"ContainerFrameItemButtonTemplate")
            b:SetID(slot);b:SetSize(CELL,CELL)
            for _,event in ipairs({"OnMouseDown","OnDragStart","OnReceiveDrag"}) do b:HookScript(event,stopSort) end
            UI.ItemFrame(b)
            buttons[key]=b
        end
        return b
    end

    -- While pins are edited, a button of ours covers the cell, so a click never uses the item.
    local function pinCover(key,cell)
        local c=pins[key]
        if not c then
            c=UI.Frame("Button",nil,frame)
            c:SetSize(CELL,CELL)
            c:SetScript("OnClick",function() S.TogglePinned(key) end)
            UI.Tooltip(c,L("pin.tooltip"),L("pin.hint"))
            pins[key]=c
        end
        c:ClearAllPoints();c:SetAllPoints(cell)
        c:SetFrameLevel(cell:GetFrameLevel()+8)
        c:Show()
    end

    local function paint(b,bag,slot,pinned,query)
        local texture,count,locked,_,readable=GetContainerItemInfo(bag,slot)
        SetItemButtonTexture(b,texture);SetItemButtonCount(b,count or 0);SetItemButtonDesaturated(b,locked,0.5,0.5,0.5)
        b.hasItem=texture and 1 or nil;b.readable=readable;b.count=count
        local link=GetContainerItemLink and GetContainerItemLink(bag,slot)
        local name,quality
        if link then
            local cached,_,q=GetItemInfo(link)
            if not cached then waiting=true end
            name,quality=cached or link:match("%[(.-)%]"),q
        end
        local quest,starts=S.Categories.IsQuest(bag,slot,name)
        local overlay=_G[b:GetName().."IconQuestTexture"]
        if quest then
            overlay:SetTexture(starts and TEXTURE_ITEM_QUEST_BANG or TEXTURE_ITEM_QUEST_BORDER);overlay:Show()
        else overlay:Hide() end
        if texture then ContainerFrame_UpdateCooldown(bag,b) else _G[b:GetName().."Cooldown"]:Hide() end
        b:SetState({empty=not texture,quality=quality,pinned=pinned})
        b:SetAlpha(query~="" and not (name and S.Lower(name):find(query,1,true)) and .25 or 1)
        b:Show()
        if GameTooltip:GetOwner()==b and b.UpdateTooltip then b.UpdateTooltip(b) end
    end

    -- Places every cell in rows of `columns`; returns the height, total and free cells.
    -- search: lowered text; pinning: pins are being edited.
    function frame:Refresh(columns,search,pinning)
        S.Categories.ResetCache()
        local view=S.GetViewSettings()
        local free=0
        total,waiting=0,false
        for _,cover in pairs(pins) do cover:Hide() end
        for bag=0,4 do
            local size=GetContainerNumSlots(bag) or 0
            local empty=GetContainerNumFreeSlots(bag)
            free=free+(empty or 0)
            for slot=1,size do
                local b=itemButton(bag,slot)
                local key=bag..":"..slot
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT",frame,"TOPLEFT",(total%columns)*STEP,-math.floor(total/columns)*STEP)
                total=total+1
                paint(b,bag,slot,view.pinned[key] and true or false,search or "")
                if pinning then pinCover(key,b) end
            end
        end
        -- IDs stay stable after a bag is removed or replaced by a smaller one.
        for key,b in pairs(buttons) do
            local bag,slot=key:match("^(%d+):(%d+)$")
            if tonumber(slot)>(GetContainerNumSlots(tonumber(bag)) or 0) then b:Hide() end
        end
        local height=math.max(1,math.ceil(total/columns))*STEP-(STEP-CELL)
        frame:SetSize(columns*STEP-(STEP-CELL),height)
        return height,total,free
    end
    -- True when some item data had not arrived at the last refresh.
    function frame:IsWaiting() return waiting end
    return frame
end
