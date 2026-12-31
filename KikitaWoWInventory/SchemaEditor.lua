local S=KikitaWoWSort
local UI=KikitaUI
local E={};S.SchemaEditor=E

local abbreviations={
    ["Оружие"]="ОРУ",["Броня"]="БРО",["Доспехи"]="БРО",["Расходуемые"]="РАС",
    ["Хозяйственные товары"]="ТВР",["Товары"]="ТВР",["Прочее"]="ПРЧ",
    ["Одежда"]="ОДЖ",["Мечи"]="МЕЧ",["Топоры"]="ТОП",["Кинжалы"]="КИН",
    ["Посохи"]="ПОС",["Луки"]="ЛУК",["Щиты"]="ЩИТ",["Ткань"]="ТКН",
    ["Кожа"]="КОЖ",["Кольчуга"]="КЛЧ",["Латы"]="ЛАТ",["Зелья"]="ЗЕЛ",
    ["Эликсиры"]="ЭЛК",["Бинты"]="БИН",["Свитки"]="СВИ",["Еда и напитки"]="ЕДА",
}
local colors={
    quest={0.92,0.70,0.05},quality={0.66,0.33,0.97},other={0.48,0.54,0.62},
    skip={0.52,0.56,0.64},weapon={0.23,0.51,0.96},armor={0.08,0.72,0.65},
    consumable={0.13,0.77,0.37},trade={0.98,0.45,0.09},misc={0.66,0.33,0.97},
}
local function label(parent,text,x,y,color,font)
    local l=UI.Label(parent,text,12,color or "textMuted",font or "GameFontHighlightSmall")
    l:SetPoint("TOPLEFT",x,y);return l
end
local function catalogInfo(rule)
    if rule.kind=="other" then return "ОСТ","other" end
    if rule.kind=="skip" then return "—","skip" end
    if rule.kind~="rule" then return "","empty" end
    local c=rule.category
    if c.kind=="quest" then return "КВ","quest" end
    if c.kind=="quality" then return "Р"..tostring(rule.rarity),"quality" end
    local value=S.Categories.Value(c,rule.rarity)
    local path=S.Categories.Label(value)
    local root,sub=path:match("^(.-) / (.+)$")
    root=root or path
    local group=({["Оружие"]="weapon",["Броня"]="armor",["Доспехи"]="armor",
        ["Расходуемые"]="consumable",["Хозяйственные товары"]="trade",["Товары"]="trade"})[root] or "misc"
    local code=(sub and abbreviations[sub]) or abbreviations[root] or ("К"..c.class..(c.sub and "/"..c.sub or ""))
    return code,group
end
local function ruleLabel(r)
    if r.kind=="rule" then return S.Categories.Label(S.Categories.Value(r.category,r.rarity)) end
    return ({other="Остальное",skip="Пропуск клетки",empty="Пустая ячейка"})[r.kind] or ""
end

function E.Create(parent,getDraft,onChange)
    local selected,drag=1,nil
    local tiles,chips={},{}
    local refresh
    local scroll=UI.Scroll(parent,648,440)
    scroll:SetPoint("TOPLEFT",0,0)
    scroll:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",0,0)
    local content=UI.Frame("Frame",nil,scroll.scroll)
    content:SetSize(636,440)
    scroll:SetContent(content)

    local ghost,dragKeys
    local function cancelDrag()
        drag=nil
        if ghost then ghost:SetScript("OnUpdate",nil);ghost:Hide() end
        if dragKeys then dragKeys:EnableKeyboard(false);dragKeys:UnregisterEvent("PLAYER_REGEN_DISABLED") end
    end
    ghost=UI.Frame("Frame",nil,UIParent)
    ghost:SetFrameStrata("TOOLTIP");ghost:SetSize(48,48);ghost:Hide()
    local ghostText=UI.Label(ghost,"",12,nil,"GameFontHighlightSmall")
    ghostText:SetPoint("CENTER")
    dragKeys=UI.Frame("Frame")
    dragKeys:EnableKeyboard(false)
    dragKeys:SetScript("OnKeyDown",function(_,key) if key=="ESCAPE" then cancelDrag() end end)
    dragKeys:SetScript("OnEvent",cancelDrag)
    UI.OnTheme(ghost,function()
        local p=UI.Pal();UI.Surface(ghost,7,p.bgElevated,p.accentBd)
    end)

    local function commit()
        onChange()
        refresh()
    end
    local sync=UI.Button(content,{label="Синхронизировать с сумками",width=205,size="sm",variant="primary",onClick=function()
        local d=getDraft();if not d then return end
        local n=0
        for bag=0,4 do n=n+(GetContainerNumSlots(bag) or 0) end
        if n<1 then S.Print("Размер сумок пока недоступен.");return end
        local result,err=S.Schema.Resize(d,n)
        if not result then S.Print(err);return end
        d.slots=result.slots
        selected=math.min(selected,#d.slots);commit()
    end})
    sync:SetPoint("TOPLEFT",0,0)
    local count=UI.Frame("Frame",nil,content)
    count:SetSize(126,22);count:SetPoint("LEFT",sync,"RIGHT",8,0)
    local countText=UI.Label(count,"",11,"textMuted","GameFontHighlightSmall")
    countText:SetPoint("CENTER")
    UI.OnTheme(count,function()
        local p=UI.Pal();UI.Surface(count,10,p.accentSoft,p.accentBd)
    end)
    local reset=UI.Button(content,{label="Сбросить схему",width=116,size="sm",variant="ghost",onClick=function()
        local d=getDraft();if not d then return end
        local defaults=S.Schema.Default(#d.slots,d.columns,d.scale,d.keys).slots
        if #d.slots==1 then defaults[2]=nil end
        d.slots=defaults
        selected=1;cancelDrag();commit()
    end})
    reset:SetPoint("TOPRIGHT",0,0)
    label(content,"Перетаскивайте ячейки мышью, наведите для крестика удаления. «ОСТ» можно только переместить.",0,-42)
    local grid=UI.Frame("Frame",nil,content)
    grid:SetPoint("TOPLEFT",0,-66)
    UI.OnTheme(grid,function()
        local p=UI.Pal();UI.Surface(grid,10,p.bgInput,p.bdSubtle)
    end)

    local function paintTile(b)
        if not b.group then return end
        local p=UI.Pal();local c=colors[b.group]
        if c and not UI.IsNative() then
            b.tint:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.tint:SetVertexColor(c[1],c[2],c[3],b.group=="skip" and 0.05 or 0.16)
            b.tint:Show()
            local factor=p.textMain[1]<0.5 and 0.55 or 1
            b.code:SetTextColor(c[1]*factor,c[2]*factor,c[3]*factor,1)
        else
            b.tint:Hide()
            if UI.IsNative() then b.code:SetFontObject("GameFontNormalSmall")
            else
                local fg=p.textMuted
                b.code:SetFontObject("GameFontHighlightSmall")
                b.code:SetTextColor(fg[1],fg[2],fg[3],1)
            end
        end
        for _,edge in ipairs(b.edges) do
            if b.index==selected and (not UI.IsNative() or not b.SetSelected) then
                local a=UI.IsNative() and {1,0.82,0} or p.accentBd
                edge:SetVertexColor(a[1],a[2],a[3],1);edge:Show()
            else edge:Hide() end
        end
        if b.SetSelected then b:SetSelected(b.index==selected) end
    end
    local function makeTile()
        local b=UI.Button(grid,{label="",width=48,size="sm",onClick=function(self)
            if self.index then selected=self.index;refresh() end
        end})
        -- Decorations sit above the native template's child textures.
        local overlay=UI.Frame("Frame",nil,b)
        overlay:SetAllPoints(b);overlay:SetFrameLevel(b:GetFrameLevel()+3)
        b.number=UI.Label(overlay,"",10,"textMuted","GameFontHighlightSmall")
        b.number:SetPoint("TOPLEFT",4,-2)
        b.code=overlay:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        b.code:SetPoint("CENTER",0,-2)
        b.tint=overlay:CreateTexture(nil,"ARTWORK")
        b.tint:SetPoint("TOPLEFT",3,-3);b.tint:SetPoint("BOTTOMRIGHT",-3,3)
        b.edges={}
        for i=1,4 do
            local t=overlay:CreateTexture(nil,"OVERLAY")
            t:SetTexture("Interface\\Buttons\\WHITE8X8");b.edges[i]=t
        end
        b.edges[1]:SetPoint("TOPLEFT",1,-1);b.edges[1]:SetPoint("TOPRIGHT",-1,-1);b.edges[1]:SetHeight(1)
        b.edges[2]:SetPoint("BOTTOMLEFT",1,1);b.edges[2]:SetPoint("BOTTOMRIGHT",-1,1);b.edges[2]:SetHeight(1)
        b.edges[3]:SetPoint("TOPLEFT",1,-1);b.edges[3]:SetPoint("BOTTOMLEFT",1,1);b.edges[3]:SetWidth(1)
        b.edges[4]:SetPoint("TOPRIGHT",-1,-1);b.edges[4]:SetPoint("BOTTOMRIGHT",-1,1);b.edges[4]:SetWidth(1)
        UI.OnTheme(b.tint,function() paintTile(b) end)
        b.remove=UI.Button(b,{label="x",width=28,height=28,size="sm",variant="danger",onClick=function()
            local d=getDraft()
            if d and b.index and S.Schema.Clear(d,b.index) then selected=b.index;commit() end
        end})
        b.remove:SetPoint("TOPRIGHT",3,3);b.remove:SetFrameLevel(b:GetFrameLevel()+5);b.remove:Hide()
        b:HookScript("OnEnter",function()
            local d=getDraft();local r=d and d.slots[b.index]
            if r and (r.kind=="rule" or r.kind=="skip") then b.remove:Show() end
        end)
        b:HookScript("OnLeave",function() if not MouseIsOver(b.remove) then b.remove:Hide() end end)
        b.remove:HookScript("OnLeave",function() if not MouseIsOver(b) then b.remove:Hide() end end)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart",function()
            local d=getDraft();local r=d and d.slots[b.index]
            if InCombatLockdown() or GetCursorInfo() or not r or r.kind=="empty" then return end
            UI.CloseAllMenus();drag=b.index
            ghost:SetSize(b:GetWidth(),b:GetHeight());ghostText:SetText(b.code:GetText() or "")
            ghost:Show()
            ghost:SetScript("OnUpdate",function(self)
                local x,y=GetCursorPosition();local scale=UIParent:GetEffectiveScale()
                self:ClearAllPoints();self:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/scale,y/scale)
            end)
            dragKeys:EnableKeyboard(true);dragKeys:RegisterEvent("PLAYER_REGEN_DISABLED")
        end)
        b:SetScript("OnDragStop",function()
            local from=drag;cancelDrag()
            local d=getDraft()
            if not from or not d or InCombatLockdown() or GetCursorInfo() or not MouseIsOver(scroll.scroll) then return end
            for _,target in ipairs(tiles) do
                if target:IsShown() and target.index and MouseIsOver(target) then
                    if from~=target.index and S.Schema.Swap(d,from,target.index) then selected=target.index;commit() end
                    return
                end
            end
        end)
        return b
    end

    local inspector=UI.Frame("Frame",nil,content)
    inspector:SetWidth(636)
    UI.OnTheme(inspector,function()
        local p=UI.Pal();UI.Surface(inspector,10,p.bgPanel,p.bdStrong)
    end)
    local heading=label(inspector,"",14,-12,"textMain")
    local catLabel=label(inspector,"Категория и подкатегория",14,-39)
    local category=UI.Dropdown(inspector,608,"empty",function(value)
        local d=getDraft();local old=d and d.slots[selected]
        if not old or old.kind=="other" then return end
        if value=="empty" or value=="skip" then d.slots[selected]={kind=value}
        else
            local c,r=S.Categories.Parse(value);if not c then return end
            d.slots[selected]={kind="rule",category=c,rarity=r,sort=old.sort or "name_asc",stack=old.stack or false}
        end
        commit()
    end,S.Categories.Tree())
    category:SetPoint("TOPLEFT",14,-56)
    local rarityLabel=label(inspector,"Фильтр редкости",14,-98)
    local sortLabel=label(inspector,"Сортировка внутри группы",322,-98)
    local rarityItems={{value="all",label="Любая редкость"}}
    for i=0,7 do rarityItems[#rarityItems+1]={value=tostring(i),label=(_G["ITEM_QUALITY"..i.."_DESC"] or tostring(i)).." ("..i..")"} end
    local rarity=UI.Dropdown(inspector,294,"all",function(value)
        local d=getDraft();local r=d and d.slots[selected]
        if r and r.kind=="rule" and not (value=="all" and r.category.kind=="quality") then
            r.rarity=tonumber(value) or "all";commit()
        else refresh() end
    end,rarityItems)
    rarity:SetPoint("TOPLEFT",14,-115)
    local sort=UI.Dropdown(inspector,300,"name_asc",function(value)
        local d=getDraft();local r=d and d.slots[selected]
        if r and (r.kind=="rule" or r.kind=="other") then r.sort=value;commit() end
    end,S.Categories.SortTree())
    sort:SetPoint("TOPLEFT",322,-115)
    local stack=UI.Check(inspector,"Состакивать одинаковые предметы (объединять неполные стаки)",false,function(value)
        local d=getDraft();local r=d and d.slots[selected]
        if r and (r.kind=="rule" or r.kind=="other") then r.stack=value;commit() end
    end)
    stack:SetPoint("TOPLEFT",14,-153)

    local orderLabel=label(content,"Итоговый порядок укладки в сумке:",0,0)
    local strip=UI.Frame("Frame",nil,content)
    strip:SetWidth(636)
    local function makeChip()
        local f=UI.Frame("Frame",nil,strip)
        f.text=UI.Label(f,"",11,nil,"GameFontHighlightSmall")
        f.text:SetPoint("CENTER")
        UI.OnTheme(f,function()
            local p=UI.Pal();UI.Surface(f,9,p.bgElevated,p.bdSubtle)
        end)
        return f
    end
    refresh=function()
        local d=getDraft()
        if not d or #d.slots==0 then cancelDrag();return end
        selected=math.max(1,math.min(selected,#d.slots))
        local cols=d.columns
        local cell=math.floor((636-20-(cols-1)*5)/cols)
        local rows=math.ceil(#d.slots/cols)
        local gridH=20+rows*cell+(rows-1)*5
        grid:SetSize(636,gridH)
        countText:SetText(#d.slots.." ячеек · "..cols.." кол.")
        for i,r in ipairs(d.slots) do
            local b=tiles[i]
            if not b then b=makeTile();tiles[i]=b end
            local code,group=catalogInfo(r)
            b.index=i;b:SetSize(cell,cell);b:ClearAllPoints()
            b:SetPoint("TOPLEFT",10+((i-1)%cols)*(cell+5),-10-math.floor((i-1)/cols)*(cell+5))
            b.number:SetText(tostring(i));b.code:SetText(code);b.remove:Hide()
            b.group=group;paintTile(b)
            b:Show()
        end
        for i=#d.slots+1,#tiles do tiles[i].index=nil;tiles[i]:Hide() end
        local r=d.slots[selected]
        heading:SetText("Слот #"..selected..": "..ruleLabel(r))
        category:SetValue(r.kind=="rule" and S.Categories.Value(r.category,r.rarity) or r.kind)
        if r.kind=="other" then catLabel:Hide();category:Hide() else catLabel:Show();category:Show() end
        local hasOptions=r.kind=="rule" or r.kind=="other"
        if hasOptions then
            local y=r.kind=="other" and -39 or -98
            sortLabel:ClearAllPoints();sortLabel:SetPoint("TOPLEFT",r.kind=="other" and 14 or 322,y)
            sort:ClearAllPoints();sort:SetPoint("TOPLEFT",r.kind=="other" and 14 or 322,y-17)
            sortLabel:Show();sort:Show();sort:SetValue(r.sort)
            stack:ClearAllPoints();stack:SetPoint("TOPLEFT",14,r.kind=="other" and -82 or -153)
            stack:SetChecked(r.stack);stack:Show()
        else sortLabel:Hide();sort:Hide();stack:Hide() end
        if r.kind=="rule" then rarityLabel:Show();rarity:Show();rarity:SetValue(tostring(r.rarity))
        else rarityLabel:Hide();rarity:Hide() end
        local inspH=r.kind=="rule" and 195 or (r.kind=="other" and 124 or 102)
        inspector:ClearAllPoints();inspector:SetPoint("TOPLEFT",0,-(66+gridH+12));inspector:SetHeight(inspH)
        local orderY=66+gridH+12+inspH+14
        orderLabel:ClearAllPoints();orderLabel:SetPoint("TOPLEFT",0,-orderY)
        strip:ClearAllPoints();strip:SetPoint("TOPLEFT",0,-orderY-19)
        local x,y,n=0,0,0
        for _,slot in ipairs(d.slots) do
            if slot.kind~="empty" then
                n=n+1
                local chip=chips[n]
                if not chip then chip=makeChip();chips[n]=chip end
                local text=ruleLabel(slot)..(slot.stack and " [стак]" or "")
                chip.text:SetText(text)
                local w=math.min(250,math.max(52,(chip.text:GetStringWidth() or 0)+20))
                if x+w>636 then x=0;y=y+28 end
                chip:SetSize(w,23);chip:ClearAllPoints();chip:SetPoint("TOPLEFT",x,-y);chip:Show()
                x=x+w+6
            end
        end
        for i=n+1,#chips do chips[i]:Hide() end
        strip:SetHeight(y+23)
        content:SetHeight(orderY+19+y+23+8)
        scroll:SyncScroll()
    end
    parent:HookScript("OnHide",function() cancelDrag();UI.CloseAllMenus() end)
    return {
        Refresh=refresh,
        UpdateCatalog=function() category:SetItems(S.Categories.Tree()) end,
        Reset=function() selected=1;cancelDrag();refresh() end,
        GetScroll=function() return scroll.scroll:GetVerticalScroll() or 0 end,
        SetScroll=function(value) scroll.scroll:SetVerticalScroll(math.max(0,math.min(tonumber(value) or 0,scroll.scroll:GetVerticalScrollRange() or 0)));scroll:SyncScroll() end,
    }
end
