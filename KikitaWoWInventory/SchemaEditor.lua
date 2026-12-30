local S=KikitaWoWSort
local UI=KikitaUI
local E={};S.SchemaEditor=E
function E.Create(parent,getDraft,onChange)
    local selected,page,drag=1,1,nil
    local buttons={}
    local function label(text,x,y)
        local l=UI.Label(parent,text,nil,nil,"GameFontHighlightSmall");l:SetPoint("TOPLEFT",x,y);return l
    end
    local function button(text,w,x,y,fn)
        local b=UI.Button(parent,{label=text,width=w,size="sm",onClick=fn});b:SetPoint("TOPLEFT",x,y);return b
    end
    local refresh
    local function change() refresh();onChange() end
    local function resize(n)
        local draft=getDraft();if not draft then return end
        local result,err=S.Schema.Resize(draft,n)
        if not result then S.Print(err);return end
        draft.slots=result.slots;selected=math.min(selected,#draft.slots)
        page=math.floor((selected-1)/(draft.columns*4))+1;change()
    end
    button("С сумками",100,0,0,function()
        local n=0;for bag=0,4 do n=n+(GetContainerNumSlots(bag) or 0) end
        if n>0 then resize(n) else S.Print("Размер сумок пока недоступен.") end
    end)
    button("+ строка",76,106,0,function() local d=getDraft();if d then resize(math.min(240,#d.slots+d.columns)) end end)
    button("− строка",76,188,0,function() local d=getDraft();if d then resize(math.max(1,#d.slots-d.columns)) end end)
    button("Сброс",66,270,0,function()
        local d=getDraft();if not d then return end
        d.slots=S.Schema.Default(#d.slots,d.columns,d.scale,d.keys).slots;selected=1;page=1;change()
    end)
    button("‹",30,348,0,function() page=math.max(1,page-1);local d=getDraft();if d then selected=(page-1)*d.columns*4+1 end;refresh() end)
    button("›",30,530,0,function()
        local d=getDraft();if d then page=math.min(math.ceil(#d.slots/(d.columns*4)),page+1);selected=(page-1)*d.columns*4+1;refresh() end
    end)
    local pageLabel=label("",385,-6)
    label("Перетащите ячейку для обмена. × очищает правило.",0,-36)
    local grid=UI.Frame("Frame",nil,parent);grid:SetPoint("TOPLEFT",0,-56);grid:SetSize(570,140)
    for i=1,64 do
        local b=UI.Button(grid,{label="",width=32,size="sm",onClick=function() end})
        b:SetSize(32,32);buttons[i]=b
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnClick",function()
            if b.index then selected=b.index;refresh() end
        end)
        b:SetScript("OnDragStart",function() if not GetCursorInfo() then drag=b.index end end)
        b:SetScript("OnDragStop",function()
            local d=getDraft();local from=drag;drag=nil
            if not d or not from or GetCursorInfo() then return end
            for _,target in ipairs(buttons) do
                if target:IsShown() and target.index and MouseIsOver(target) then
                    S.Schema.Swap(d,from,target.index);selected=target.index;change();return
                end
            end
        end)
        b:SetScript("OnEnter",function()
            local d=getDraft();local slot=d and d.slots[b.index]
            if slot then
                GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
                GameTooltip:SetText(slot.kind=="rule" and S.Categories.Label(S.Categories.Value(slot.category,slot.rarity)) or
                    ({other="Остальное",skip="Пропуск",empty="Пусто"})[slot.kind])
                GameTooltip:Show()
                if slot.kind~="empty" and slot.kind~="other" then b.remove:Show() end
            end
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide();if not MouseIsOver(b.remove) then b.remove:Hide() end end)
        b.remove=UI.Button(b,{label="×",width=17,size="sm",variant="danger",onClick=function()
            local d=getDraft();if d and b.index then S.Schema.Clear(d,b.index);selected=b.index;change() end
        end})
        b.remove:SetSize(17,17);b.remove:SetPoint("TOPRIGHT",4,4);b.remove:Hide()
        b.remove:SetScript("OnLeave",function() if not MouseIsOver(b) then b.remove:Hide() end end)
    end
    local selectedLabel=label("",0,-205)
    local category=UI.Dropdown(parent,310,"empty",function(value)
        local d=getDraft();if not d or d.slots[selected].kind=="other" then return end
        local old=d.slots[selected]
        if value=="empty" or value=="skip" then d.slots[selected]={kind=value}
        else
            local c,r=S.Categories.Parse(value);if not c then return end
            d.slots[selected]={kind="rule",category=c,rarity=r,sort=old.sort or "name_asc",stack=old.stack or false}
        end
        change()
    end,S.Categories.Tree());category:SetPoint("TOPLEFT",0,-231)
    local rarityItems={{value="all",label="Любая редкость"}}
    for i=0,7 do rarityItems[#rarityItems+1]={value=tostring(i),label="Редкость "..i} end
    local rarity=UI.Dropdown(parent,145,"all",function(v)
        local d=getDraft();local r=d and d.slots[selected]
        if r and r.kind=="rule" then
            if v=="all" and r.category.kind=="quality" then refresh();return end
            r.rarity=tonumber(v) or "all";change()
        end
    end,rarityItems);rarity:SetPoint("TOPLEFT",320,-231)
    local sort=UI.Dropdown(parent,240,"name_asc",function(v)
        local d=getDraft();local r=d and d.slots[selected]
        if r and (r.kind=="rule" or r.kind=="other") then r.sort=v;change() end
    end,S.Categories.SortTree());sort:SetPoint("TOPLEFT",0,-276)
    local stack=UI.Check(parent,"Объединять одинаковые стопки",false,function(v)
        local d=getDraft();local r=d and d.slots[selected]
        if r and (r.kind=="rule" or r.kind=="other") then r.stack=v;onChange() end
    end);stack:SetPoint("TOPLEFT",255,-280)
    local destination=UI.Input(parent,76,"",nil,true,"sm");destination:SetPoint("TOPLEFT",0,-316)
    button("Обмен с №",98,82,-316,function()
        local d=getDraft();local dest=tonumber(destination:GetText())
        if d and dest then
            local ok,err=S.Schema.Swap(d,selected,dest)
            if ok then selected=dest;page=math.floor((dest-1)/(d.columns*4))+1;change() else S.Print(err) end
        end
    end)
    refresh=function()
        local d=getDraft()
        if not d then drag=nil;return end
        selected=math.min(selected,#d.slots)
        local per=d.columns*4;local pages=math.max(1,math.ceil(#d.slots/per))
        page=math.min(page,pages)
        pageLabel:SetText(page.."/"..pages.." · "..#d.slots)
        for i,b in ipairs(buttons) do
            local idx=(page-1)*per+i
            if i<=per and idx<=#d.slots then
                local r=d.slots[idx]
                local code=({empty="·",skip="—",other="ОСТ"})[r.kind]
                if r.kind=="rule" then
                    local c=r.category
                    code=c.kind=="quest" and "КВ" or c.kind=="quality" and ("Р"..r.rarity) or ("К"..c.class..(c.sub and "/"..c.sub or ""))
                end
                b.index=idx;b:SetText(code);b:ClearAllPoints()
                b:SetPoint("TOPLEFT",((i-1)%d.columns)*35,-math.floor((i-1)/d.columns)*35)
                if idx==selected then b:LockHighlight() else b:UnlockHighlight() end
                b.remove:Hide();b:Show()
            else b.index=nil;b:Hide() end
        end
        local r=d.slots[selected]
        selectedLabel:SetText("Ячейка "..selected.." · "..(r.kind=="rule" and S.Categories.Label(S.Categories.Value(r.category,r.rarity)) or
            ({other="Остальное",skip="Пропуск",empty="Пусто"})[r.kind]))
        category:SetValue(r.kind=="rule" and S.Categories.Value(r.category,r.rarity) or r.kind)
        if r.kind=="other" then category:Hide() else category:Show() end
        if r.kind=="rule" then rarity:SetValue(tostring(r.rarity));rarity:Show() else rarity:Hide() end
        if r.kind=="rule" or r.kind=="other" then
            sort:SetValue(r.sort);sort:Show();stack:SetChecked(r.stack);stack:Show()
        else sort:Hide();stack:Hide() end
    end
    parent:HookScript("OnHide",function() drag=nil;GameTooltip:Hide() end)
    return {Refresh=refresh,UpdateCatalog=function() category:SetItems(S.Categories.Tree()) end,Reset=function() selected=1;page=1;drag=nil;refresh() end}
end
