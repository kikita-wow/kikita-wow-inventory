-- The bag window: items, search and money.
local UI=KikitaUI
local S=KikitaWoWSort
local L=S.L
local Schema=S.Schema
local PAD,TOP=16,76
local MINW=Schema.MinColumns*S.Bags.Step-(S.Bags.Step-S.Bags.Cell)+PAD*2

local window,bags,search,alert,progress,money,footer,loading
local sortButton,pinButton,schemaButton,keepButton
local query,pinning="",false
local notice -- {text,kind,expires}
local liveColumns,arranging

-- The player's scale sizes the item cells only; the window follows the UI's own.
local function gridWidth(columns,scale) return (columns*S.Bags.Step-(S.Bags.Step-S.Bags.Cell))*scale end
local function widthFor(columns)
    return math.max(MINW,math.floor(gridWidth(columns,S.GetViewSettings().scale)+.5)+PAD*2)
end
local COIN=14 -- height of the money line: digits and coin icons
-- How many columns fit a window of this width; the inverse of widthFor.
local function columnsFor(width)
    local scale=S.GetViewSettings().scale
    local columns=math.floor(((width-PAD*2+.5)/scale+S.Bags.Step-S.Bags.Cell)/S.Bags.Step)
    return math.max(Schema.MinColumns,math.min(Schema.MaxColumns,columns))
end
local function coins(amount)
    if GetCoinTextureString then return GetCoinTextureString(amount or 0,COIN) end
    return tostring(math.floor((amount or 0)/10000))
end
local function sortKey()
    local key=GetBindingKey("KIKITA_WOW_SORT")
    return key and key:gsub("(%a)%-","%1 + ") or L("keys.none")
end

local function highlightBags(shown)
    if MainMenuBarBackpackButton then MainMenuBarBackpackButton:SetChecked(shown) end
    for bag=1,4 do
        local b=_G["CharacterBag"..(bag-1).."Slot"]
        if b then b:SetChecked(shown and (GetContainerNumSlots(bag) or 0)>0) end
    end
end

-- Places everything under the header for the current width.
local function arrange()
    if not window or not window:IsShown() then return end
    local view=S.GetViewSettings()
    local columns=liveColumns or view.columns
    local width=widthFor(columns)
    local inner=width-PAD*2
    local y=TOP
    local running=S.IsRunning()

    search:SetWidth(inner);y=y+42

    if running then
        alert:Hide()
        progress:SetWidth(inner);progress:ClearAllPoints();progress:SetPoint("TOPLEFT",PAD,-y)
        progress:SetValue(nil,L("bags.sorting"));progress:Show()
        y=y+progress:GetHeight()+10
    else
        progress:Hide();progress:SetValue(0,"")
        if notice then
            alert:ClearAllPoints();alert:SetPoint("TOPLEFT",PAD,-y)
            alert:SetWidth(inner);alert:Set(notice.text,notice.kind);alert:Show()
            y=y+alert:GetHeight()+10
        else alert:Hide() end
    end

    local scale=view.scale
    local left=PAD+math.max(0,((liveColumns and window:GetWidth() or width)-PAD*2-gridWidth(columns,scale))/2)
    bags:SetScale(scale)
    -- Offsets of a scaled frame are counted in its own units.
    bags:ClearAllPoints();bags:SetPoint("TOPLEFT",window,"TOPLEFT",left/scale,-y/scale)
    local height,total,free=bags:Refresh(columns,query,pinning)
    y=y+height*scale

    loading:Hide()
    if bags:IsWaiting() then
        loading:ClearAllPoints();loading:SetPoint("TOPLEFT",PAD,-y-10);loading:Show()
        y=y+26
    end
    money:SetText(coins(GetMoney and GetMoney() or 0))
    footer:SetText(pinning and L("pin.footer") or "")
    y=y+10+18+12

    window:SetSubtitle(L("bags.free",free,total))
    sortButton:SetIcon(running and "stop" or "sort")
    keepButton:SetSelected(view.keepOpen)
    if UI.KeepOpen then UI.KeepOpen(window,view.keepOpen) end
    pinButton:SetSelected(pinning);schemaButton:SetSelected(S.IsSchemaShown and S.IsSchemaShown() or false)

    arranging=true
    -- While a side is dragged the width follows the cursor, not the columns.
    if liveColumns then window:SetHeight(y) else window:SetSize(width,y) end
    arranging=false
end

function S.ShowNotice(text,kind)
    if not window or not window:IsShown() then return end
    notice={text=text,kind=kind or "warn",expires=kind=="ok" and GetTime()+6 or nil}
    arrange()
end
function S.ClearNotice() notice=nil end

local function create()
    window=UI.Dialog("KikitaWoWInventoryWindow",L("window.settings"),MINW,300,L("bags.free",0,0))

    local function iconButton(name,index,onClick,title,text,variant)
        local h=UI.CtrlH("md")
        local b=UI.Button(window,{iconName=name,width=h,height=h,variant=variant,onClick=onClick})
        b:SetPoint("TOPRIGHT",-14-(h+4)*index,-14)
        UI.Tooltip(b,title,text)
        return b
    end
    -- The close button stands in the same row, so it takes the same size.
    window.close:SetSize(UI.CtrlH("md"),UI.CtrlH("md"));window.close:ClearAllPoints();window.close:SetPoint("TOPRIGHT",-14,-14)
    S.Categories.Build()
    iconButton("gear",1,function() S.OpenSettings() end,L("button.settings"))
    schemaButton=iconButton("grid",2,function() S.ToggleSchema() end,L("tab.schema"),L("schema.tooltip"))
    pinButton=iconButton("lock",3,function()
        pinning=not pinning;arrange()
    end,L("pin.tooltip"),L("pin.hint"))
    keepButton=iconButton("clip",4,function()
        S.SetKeepOpen(not S.GetViewSettings().keepOpen)
    end,L("keep.tooltip"),L("keep.hint"))
    sortButton=iconButton("sort",5,function() S.Start();arrange() end,L("button.sort"),function() return sortKey().."\n"..L("sort.tooltip") end,"primary")

    search=UI.Search(window,MINW-PAD*2,L("search.placeholder"),function(text) query=S.Lower(text);arrange() end)
    search:SetPoint("TOPLEFT",PAD,-TOP)
    alert=UI.Alert(window,MINW-PAD*2,"","warn");alert:Hide()
    progress=UI.Progress(window,MINW-PAD*2,0,"");progress:Hide()
    bags=S.Bags.Create(window)

    loading=UI.Frame("Frame",nil,window);loading:SetSize(240,16)
    local spinner=UI.Spinner(loading,14);spinner:SetPoint("LEFT",0,0)
    local loadingText=UI.Label(loading,L("sort.uncached"),12,"textMuted","GameFontHighlightSmall")
    loadingText:SetPoint("LEFT",spinner,"RIGHT",6,0)
    loading:Hide()
    money=UI.Label(window,"",COIN,"textMain","GameFontHighlight")
    money:SetPoint("BOTTOMRIGHT",-PAD,14)
    footer=UI.Label(window,"",12,"textMuted","GameFontHighlightSmall")
    footer:SetPoint("BOTTOMLEFT",PAD,14)

    local tick=UI.Frame("Frame",nil,window)
    local wait=0
    tick:SetScript("OnUpdate",function(_,elapsed)
        wait=wait+(elapsed or 0)
        if wait<.5 then return end
        wait=0
        if notice and notice.expires and GetTime()>=notice.expires then notice=nil;arrange()
        elseif bags:IsWaiting() then arrange() end
    end)

    window:HookScript("OnDragStop",function()
        local point,_,relativePoint,x,y=window:GetPoint()
        S.SavePosition({point=point,relativePoint=relativePoint,x=x,y=y})
    end)
    window:HookScript("OnShow",function() arrange();highlightBags(true);PlaySound("igBackPackOpen") end)
    window:HookScript("OnHide",function()
        highlightBags(false);GameTooltip:Hide()
        pinning=false;notice=nil;liveColumns=nil
        if S.IsRunning() then S.Stop(L("stop.closed"),"warn") end
    end)
    local p=S.GetPosition()
    if p then window:ClearAllPoints();window:SetPoint(p.point,UIParent,p.relativePoint,p.x,p.y) end

    -- Stretching changes the number of columns: cells keep their size.
    if UI.Resizable then
        local size={}
        UI.Resizable(window,{horizontal=true,minWidth=MINW,
            store=function() size.width=widthFor(S.GetViewSettings().columns);return size end,
            snapWidth=function(w) return widthFor(columnsFor(w)) end,
            onResize=function(w)
                if arranging or not window:IsShown() or not (window.IsSizing and window.IsSizing()) then return end
                local columns=columnsFor(w)
                if columns~=(liveColumns or S.GetViewSettings().columns) then liveColumns=columns;arrange() end
            end,
            onStop=function()
                local columns=liveColumns;liveColumns=nil
                if columns then S.SetColumns(columns) end
                local point,_,relativePoint,x,y=window:GetPoint()
                S.SavePosition({point=point,relativePoint=relativePoint,x=x,y=y})
                arrange()
            end})
    end
end

function S.RefreshInventory() arrange() end

function S.OpenInventory()
    if not UIParent:IsShown() then return end
    if CanOpenPanels and not CanOpenPanels() then return end
    if not window then create() end
    window:Show();UI.FocusDialog(window);arrange()
end
function S.CloseInventory() if window then window:Hide() end end
-- The game closing windows on its own (quests, merchants, teleports, Escape).
-- The paperclip keeps ours; the bag key and the cross still close it.
function S.AutoCloseInventory()
    if not S.GetViewSettings().keepOpen then S.CloseInventory() end
end
function S.ToggleInventory()
    if IsOptionFrameOpen and IsOptionFrameOpen() then return end
    if window and window:IsShown() then S.CloseInventory() else S.OpenInventory() end
end
function S.IsInventoryShown() return window and window:IsShown() and true or false end

UI.RegisterView("inventory-bags",S.GetViewStore,function()
    return UI.CaptureDialog(window)
end,function(state)
    S.OpenInventory();UI.RestoreDialog(window,state)
end)
