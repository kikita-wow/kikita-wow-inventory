-- The sorting schema editor: its own stretchable window beside the bags.
local UI=KikitaUI
local S=KikitaWoWSort
local L=S.L
local E={};S.SchemaView=E

local CELL,STEP,SIDE,GAP=37,40,300,12
local PAD,TOP,HEAD=16,76,40
local MINW,MINH=6*STEP-(STEP-CELL)+14+GAP+SIDE+PAD*2,TOP+HEAD+330+PAD

-- Client item names come from Locales; unknown ones are shortened from the name.
local abbreviations,groups={},{}
for _,game in ipairs(S.game) do
    for name,code in pairs(game.abbreviations) do abbreviations[name]=code end
    for name,group in pairs(game.groups) do groups[name]=group end
end
local function shorten(name)
    local code,count="",0
    for char in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if not char:find("^[%s%p]") then code=code..(#char==1 and char:upper() or char);count=count+1 end
        if count==3 then break end
    end
    return code
end
local tones={quest="gold",weapon="accentText",armor="ok",consumable="warn",skip="textMuted",other="textMuted"}

local function tileInfo(rule)
    if rule.kind=="other" then return L("code.other"),"other" end
    if rule.kind=="skip" then return "—","skip" end
    if rule.kind~="rule" then return "","empty" end
    local c=rule.category
    if c.kind=="quest" then return L("code.quest"),"quest" end
    if c.kind=="quality" then return L("code.quality",tostring(rule.rarity)),"quality" end
    local path=S.Categories.Label(S.Categories.Value(c,rule.rarity))
    local root,sub=path:match("^(.-) / (.+)$")
    root=root or path
    local name=sub or root
    return abbreviations[name] or abbreviations[root] or shorten(name),groups[root] or "misc"
end
local function ruleLabel(r)
    if r.kind=="rule" then return S.Categories.Label(S.Categories.Value(r.category,r.rarity)) end
    return L("slot."..r.kind)
end

local function label(parent,text,tone)
    local l=UI.Label(parent,text,12,tone or "textMuted","GameFontHighlightSmall")
    l:SetJustifyH("LEFT")
    return l
end

local function build(parent)
    local frame=UI.Frame("Frame",nil,parent)
    local selected,drag,width,height=1,nil,MINW-PAD*2,MINH-TOP-PAD
    local tiles,chips={},{}
    local refresh

    local function draft() return S.GetSettings() end
    local function commit(data)
        local ok,reason=S.SaveSettings(data)
        if not ok then S.Notify(reason or L("save.failed"),"danger") end
        refresh()
    end

    local reset=UI.Button(frame,{label=L("editor.reset"),width=130,size="sm",variant="ghost",onClick=function()
        local d=draft()
        d.slots=S.Schema.Default().slots
        selected=1;commit(d)
    end})
    reset:SetPoint("TOPRIGHT",0,0)
    local help=label(frame,L("editor.help"))
    help:SetPoint("LEFT",frame,"TOPLEFT",0,-14)

    local well=UI.Scroll(frame,100,100)
    well:SetPoint("TOPLEFT",0,-HEAD)
    local grid=UI.Frame("Frame",nil,well.scroll)
    well:SetContent(grid)

    local side=UI.Frame("Frame",nil,frame)
    side:SetWidth(SIDE)
    side:SetPoint("TOPRIGHT",0,-HEAD)

    local inspector=UI.Frame("Frame",nil,side)
    inspector:SetWidth(SIDE)
    inspector:SetPoint("TOPLEFT",0,0)
    UI.OnTheme(inspector,function()
        local p=UI.Pal();UI.Surface(inspector,7,p.bgPanel,p.bdSubtle)
    end)
    local heading=label(inspector,"","textMain")
    heading:SetPoint("TOPLEFT",12,-12);heading:SetWidth(SIDE-24);heading:SetHeight(14)
    local catLabel=label(inspector,L("editor.category"))
    local category=UI.Dropdown(inspector,SIDE-24,"empty",function(value)
        local d=draft();local old=d.slots[selected]
        if not old or old.kind=="other" then return end
        if value=="empty" or value=="skip" then d.slots[selected]={kind=value}
        else
            local c,r=S.Categories.Parse(value);if not c then return end
            d.slots[selected]={kind="rule",category=c,rarity=r,sort=old.sort or "name_asc",stack=old.stack or false}
        end
        commit(d)
    end,S.Categories.Tree())
    local rarityLabel=label(inspector,L("editor.rarity"))
    local rarityItems={{value="all",label=L("editor.anyRarity")}}
    for i=0,7 do rarityItems[#rarityItems+1]={value=tostring(i),label=(_G["ITEM_QUALITY"..i.."_DESC"] or L("quality."..i)).." ("..i..")"} end
    local rarity=UI.Dropdown(inspector,SIDE-24,"all",function(value)
        local d=draft();local r=d.slots[selected]
        if r and r.kind=="rule" and not (value=="all" and r.category.kind=="quality") then
            r.rarity=tonumber(value) or "all";commit(d)
        else refresh() end
    end,rarityItems)
    local sortLabel=label(inspector,L("editor.sort"))
    local sort=UI.Dropdown(inspector,SIDE-24,"name_asc",function(value)
        local d=draft();local r=d.slots[selected]
        if r and (r.kind=="rule" or r.kind=="other") then r.sort=value;commit(d) end
    end,S.Categories.SortTree())
    local stack=UI.Check(inspector,L("editor.stack"),false,function(value)
        local d=draft();local r=d.slots[selected]
        if r and (r.kind=="rule" or r.kind=="other") then r.stack=value;commit(d) end
    end)

    local clear=UI.Button(inspector,{label=L("editor.clear"),width=SIDE-24,size="sm",variant="primary",onClick=function()
        local d=draft()
        if S.Schema.Clear(d,selected) then commit(d) end
    end})
    local remove=UI.Button(inspector,{label=L("editor.remove"),width=SIDE-24,size="sm",variant="danger",onClick=function()
        local d=draft()
        if S.Schema.Remove(d,selected) then selected=math.min(selected,#d.slots);commit(d) end
    end})

    local orderLabel=label(side,L("editor.order"))
    local order=UI.Scroll(side,SIDE,60)
    local strip=UI.Frame("Frame",nil,order.scroll)
    strip:SetWidth(SIDE-16)
    order:SetContent(strip)

    -- The copy of a dragged tile follows the cursor.
    local function face(tile)
        local over=UI.Overlay(tile,3)
        tile.number=UI.Label(over,"",10,"textMuted","GameFontHighlightSmall")
        tile.number:SetPoint("TOPLEFT",tile,"TOPLEFT",3,-2)
        tile.code=UI.Label(over,"",12,"textMain","GameFontHighlightSmall")
        tile.code:SetPoint("CENTER",tile,"CENTER",0,-3)
    end
    local ghost=UI.ItemSlot(UIParent)
    ghost:EnableMouse(false);ghost:SetFrameStrata("TOOLTIP");ghost:Hide()
    face(ghost)
    local keys=UI.Frame("Frame")
    keys:EnableKeyboard(false)
    local function cancelDrag()
        drag=nil
        ghost:SetScript("OnUpdate",nil);ghost:Hide()
        keys:EnableKeyboard(false);keys:UnregisterEvent("PLAYER_REGEN_DISABLED")
    end
    keys:SetScript("OnKeyDown",function(_,key) if key=="ESCAPE" then cancelDrag() end end)
    keys:SetScript("OnEvent",cancelDrag)

    local function makeTile()
        local b=UI.ItemSlot(grid,function(_,self)
            if self.index then selected=self.index;refresh() end
        end)
        face(b)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart",function()
            local r=draft().slots[b.index]
            if InCombatLockdown() or GetCursorInfo() or not r or r.kind=="empty" then return end
            UI.CloseAllMenus();drag=b.index
            ghost:SetItem({});ghost.number:SetText(b.number:GetText() or "");ghost.code:SetText(b.code:GetText() or "")
            ghost:SetScale(b:GetEffectiveScale()/UIParent:GetEffectiveScale())
            ghost:Show()
            ghost:SetScript("OnUpdate",function(self)
                local x,y=GetCursorPosition();local scale=self:GetEffectiveScale()
                self:ClearAllPoints();self:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/scale,y/scale)
            end)
            keys:EnableKeyboard(true);keys:RegisterEvent("PLAYER_REGEN_DISABLED")
        end)
        b:SetScript("OnDragStop",function()
            local from=drag;cancelDrag()
            if not from or InCombatLockdown() or GetCursorInfo() or not MouseIsOver(well.scroll) then return end
            local d=draft()
            for _,target in ipairs(tiles) do
                if target:IsShown() and target.index and MouseIsOver(target) then
                    if from~=target.index and S.Schema.Swap(d,from,target.index) then selected=target.index;commit(d) end
                    return
                end
            end
        end)
        return b
    end

    -- The last tile adds a cell and selects it.
    local add=UI.ItemSlot(grid,function()
        local d=draft()
        local index=S.Schema.Add(d)
        if index then
            selected=index;commit(d)
            well.scroll:SetVerticalScroll(well.scroll:GetVerticalScrollRange() or 0);well:SyncScroll()
        end
    end)
    face(add);add.code:SetText("+");add.code:SetTone("textMuted");add:SetItem(nil)

    local function layoutInspector(r)
        local y=-36
        local function row(title,control)
            title:ClearAllPoints();title:SetPoint("TOPLEFT",inspector,"TOPLEFT",12,y);title:Show()
            control:ClearAllPoints();control:SetPoint("TOPLEFT",inspector,"TOPLEFT",12,y-18);control:Show()
            y=y-62
        end
        for _,part in ipairs({catLabel,category,rarityLabel,rarity,sortLabel,sort,stack,clear,remove}) do part:Hide() end
        if r.kind~="other" then
            category:SetValue(r.kind=="rule" and S.Categories.Value(r.category,r.rarity) or r.kind)
            row(catLabel,category)
        end
        if r.kind=="rule" then rarity:SetValue(tostring(r.rarity));row(rarityLabel,rarity) end
        if r.kind=="rule" or r.kind=="other" then
            sort:SetValue(r.sort);row(sortLabel,sort)
            -- Closed, the list has to say what it sorts by, not only which way.
            sort.label:SetText(S.Categories.SortLabel(r.sort))
            stack:SetChecked(r.stack);stack:ClearAllPoints();stack:SetPoint("TOPLEFT",inspector,"TOPLEFT",12,y);stack:Show()
            y=y-28
        end
        if r.kind~="other" then
            y=y-6
            if r.kind~="empty" then
                clear:ClearAllPoints();clear:SetPoint("TOPLEFT",inspector,"TOPLEFT",12,y);clear:Show()
                y=y-34
            end
            remove:ClearAllPoints();remove:SetPoint("TOPLEFT",inspector,"TOPLEFT",12,y);remove:Show()
            y=y-34
        end
        inspector:SetHeight(-y+6)
        return -y+6
    end

    local function layoutOrder(slots)
        local x,y,n=0,0,0
        for _,slot in ipairs(slots) do
            if slot.kind~="empty" then
                n=n+1
                local chip=chips[n]
                if not chip then chip=UI.Pill(strip,"");chips[n]=chip end
                chip:Set(ruleLabel(slot)..(slot.stack and (" "..L("editor.stackMark")) or ""))
                local width=math.min(SIDE-16,chip:GetWidth())
                if x>0 and x+width>SIDE-16 then x=0;y=y+28 end
                chip:SetWidth(width);chip:ClearAllPoints();chip:SetPoint("TOPLEFT",x,-y);chip:Show()
                x=x+width+6
            end
        end
        for i=n+1,#chips do chips[i]:Hide() end
        strip:SetHeight(y+24)
    end

    refresh=function()
        local d=draft()
        selected=math.max(1,math.min(selected,#d.slots))
        -- The tiles take whatever width the side panel leaves.
        local scale=S.GetViewSettings().scale
        local columns=math.max(1,math.floor(((width-E.Side-14)/scale+STEP-CELL)/STEP+.001))
        local gridW=(columns*STEP-(STEP-CELL))*scale
        local viewH=height-HEAD
        local plus=#d.slots<240
        local rows=math.ceil((#d.slots+(plus and 1 or 0))/columns)
        local gridH=(rows*STEP-(STEP-CELL))*scale
        for i,r in ipairs(d.slots) do
            local b=tiles[i]
            if not b then b=makeTile();tiles[i]=b end
            local code,group=tileInfo(r)
            b.index=i;b:SetScale(scale);b:ClearAllPoints()
            b:SetPoint("TOPLEFT",((i-1)%columns)*STEP,-math.floor((i-1)/columns)*STEP)
            b.number:SetText(tostring(i));b.code:SetText(code);b.code:SetTone(tones[group] or "textMain")
            b:SetItem(r.kind~="empty" and {} or nil);b:SetSelected(i==selected)
            b:Show()
        end
        for i=#d.slots+1,#tiles do tiles[i].index=nil;tiles[i]:Hide() end
        if plus then
            add:SetScale(scale);add:ClearAllPoints()
            add:SetPoint("TOPLEFT",(#d.slots%columns)*STEP,-math.floor(#d.slots/columns)*STEP)
            add:Show()
        else add:Hide() end
        grid:SetSize(gridW,gridH)
        local slot=d.slots[selected]
        heading:SetText(L("editor.slot",selected,ruleLabel(slot)))
        local inspectorH=layoutInspector(slot)
        well:SetSize(gridW+(gridH>viewH and 14 or 0),viewH)
        side:SetHeight(viewH)
        orderLabel:ClearAllPoints();orderLabel:SetPoint("TOPLEFT",side,"TOPLEFT",0,-inspectorH-10)
        order:ClearAllPoints();order:SetPoint("TOPLEFT",side,"TOPLEFT",0,-inspectorH-28)
        order:SetSize(SIDE,math.max(28,viewH-inspectorH-28))
        layoutOrder(d.slots)
        well:SyncScroll();order:SyncScroll()
        frame:SetSize(width,height)
    end

    function frame:Refresh() refresh() end
    function frame:Layout(w,h) width,height=w,h;refresh() end
    function frame:Open() category:SetItems(S.Categories.Tree()) end
    function frame:GetScroll() return well.scroll:GetVerticalScroll() or 0 end
    function frame:SetScroll(value)
        well.scroll:SetVerticalScroll(math.max(0,math.min(tonumber(value) or 0,well.scroll:GetVerticalScrollRange() or 0)))
        well:SyncScroll()
    end
    frame:HookScript("OnHide",function() cancelDrag();UI.CloseAllMenus() end)
    return frame
end
E.Side=SIDE+GAP

local window,editor,saved
local function relayout()
    if window and window:IsShown() then editor:Layout(window:GetWidth()-PAD*2,window:GetHeight()-TOP-PAD) end
end
local function place()
    local point,_,relativePoint,x,y=window:GetPoint()
    S.SaveSchemaPosition({point=point,relativePoint=relativePoint,x=x,y=y})
end
local function create()
    window=UI.Dialog("KikitaWoWInventorySchema",L("tab.schema"),
        math.max(MINW,10*STEP+E.Side+PAD*2+14),MINH)
    editor=build(window);editor:SetPoint("TOPLEFT",PAD,-TOP)
    local position=S.GetSchemaPosition()
    window:ClearAllPoints()
    if position then window:SetPoint(position.point,UIParent,position.relativePoint,position.x,position.y)
    else window:SetPoint("LEFT",UIParent,"LEFT",16,0) end -- beside the bags, not over them
    window:HookScript("OnDragStop",place)
    window:HookScript("OnShow",function() relayout();S.RefreshInventory() end)
    window:HookScript("OnHide",function() S.RefreshInventory() end)
    window:HookScript("OnSizeChanged",relayout)
    if UI.Resizable then
        saved={}
        UI.Resizable(window,{minWidth=MINW,minHeight=MINH,
            store=function()
                local size=S.GetSchemaSize()
                saved.width,saved.height=size and size.width or window:GetWidth(),size and size.height or window:GetHeight()
                return saved
            end,
            onStop=function() S.SaveSchemaSize(saved.width,saved.height);place() end})
    end
end

-- reload: the stored size changed, as after an import.
function S.RefreshSchema(reload)
    if not window then return end
    if reload and window.LoadSize then window.LoadSize() end
    relayout()
end
function S.IsSchemaShown() return window and window:IsShown() and true or false end
function S.OpenSchema()
    S.Categories.Build()
    if not window then create() end
    editor:Open()
    window:Show();UI.FocusDialog(window);relayout()
end
function S.ToggleSchema()
    if S.IsSchemaShown() then window:Hide() else S.OpenSchema() end
end

UI.RegisterView("inventory-schema",S.GetViewStore,function()
    local state=UI.CaptureDialog(window)
    if state then state.scroll=editor:GetScroll() end
    return state
end,function(state)
    S.OpenSchema();UI.RestoreDialog(window,state)
    if state.scroll then editor:SetScroll(state.scroll) end
end)
