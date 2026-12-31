local root=arg[1]
KikitaUI={apiVersion=1,RegisterView=function() end,Frame=function(_,name)
    local f={scripts={}}
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:RegisterEvent() end
    function f:SetOwner() end
    function f:ClearLines() end
    function f:SetBagItem() end
    function f:NumLines() return 0 end
    function f:Hide() end
    if name then _G[name]=f end;return f
end}
UIParent={};SlashCmdList={};DEFAULT_CHAT_FRAME={AddMessage=function() end}
function GetAuctionItemClasses() return "Consumable","Container","Weapon","Gem","Armor","Reagent","Projectile","Trade","Generic","Recipe","Quiver","Задания" end
function GetAuctionItemSubClasses(i) if i==3 then return "Bow","Sword" elseif i==1 then return "Potion","Food" end end
local catalog={
 a={"Bow",2,20,"Weapon","Bow",1,1},b={"Sword",1,15,"Weapon","Sword",1,1},
 p={"Potion",1,2,"Consumable","Potion",20,1},q={"Quest",1,1,"Задания","",1,0},
 h={"Herb",1,1,"Trade","Herb",20,32},x={"Potion",1,2,"Consumable","Potion",20,1}
}
local bags,capacity,families,clock,combat,cursor,ops,locked,unloaded
function GetItemInfo(link)
    if unloaded then return end
    local c=catalog[link];return c[1],link,c[2],c[3],1,c[4],c[5],c[6],""
end
function GetItemFamily(link) return catalog[link][7] end
function GetContainerNumSlots(b) return capacity[b] or 0 end
function GetContainerNumFreeSlots(b) return 0,families[b] or 0 end
function GetContainerItemInfo(b,s)
    local v=bags[b][s];if v then return 1,v.n,locked,1,nil,nil,v.id end
end
function GetContainerItemQuestInfo() return false end
function CursorHasItem() return cursor~=nil end
function GetCursorInfo() if cursor then return "item" end end
function InCombatLockdown() return combat end
function GetTime() return clock end
function GetBindingKey() end
function PickupContainerItem(b,s)
    ops=ops+1
    local v=bags[b][s]
    if cursor and v and cursor.id==v.id and v.n<catalog[v.id][6] then
        local n=math.min(cursor.n,catalog[v.id][6]-v.n);v.n=v.n+n;cursor.n=cursor.n-n;if cursor.n==0 then cursor=nil end
    else bags[b][s],cursor=cursor,v end
end
for _,f in ipairs({"Bootstrap","Schema","Categories","Planner","Config","Diagnostics","Sort"}) do assert(loadfile(root..f..".lua"))() end
local S=KikitaWoWSort
local function reset()
    bags={[0]={},{},{},{},{}};capacity={[0]=12};families={};clock=0;combat=false;cursor=nil;ops=0;locked=false;unloaded=false
end
local function put(s,id,n,b) bags[b or 0][s]={id=id,n=n or 1} end
local function tick() clock=clock+.2;local f=KikitaWoWSortEvents.scripts.OnUpdate;if f then f(nil,.2) end end
local function finish() for i=1,600 do if not S.IsRunning() then break end;tick() end;assert(not S.IsRunning()) end
local function totals()
    local out={};for _,bag in pairs(bags) do for _,v in pairs(bag) do out[v.id]=(out[v.id] or 0)+v.n end end;return out
end
local function preserve(old)
    local new=totals();for k,v in pairs(old) do assert(new[k]==v,k) end
    for k,v in pairs(new) do assert(old[k]==v,k) end
    assert(not cursor)
end
reset();S.Categories.Build()
local d=S.Schema.Default(12)
d.slots[1]={kind="rule",category={kind="auction",class=3,sub=1},rarity="all",sort="name_asc",stack=false}
d.slots[2]={kind="rule",category={kind="auction",class=3,sub=2},rarity="all",sort="name_asc",stack=false}
d.slots[3]={kind="skip"}
d.slots[4]={kind="rule",category={kind="auction",class=1,sub=1},rarity="all",sort="qty_desc",stack=true}
d.slots[5]={kind="rule",category={kind="quest"},rarity="all",sort="name_asc",stack=true}
d.slots[12]={kind="other",sort="name_asc",stack=true}
assert(S.SaveSettings(d))
put(1,"q");put(2,"p",3);put(4,"a");put(6,"b");put(8,"p",4);put(9,"x",2)
local old=totals();S.Start();finish();preserve(old)
assert(bags[0][1].id=="a" and bags[0][2].id=="b" and not bags[0][3])
assert(bags[0][4].id=="p" and bags[0][4].n==7 and bags[0][5].id=="x" and bags[0][6].id=="q")
math.randomseed(2424)
for run=1,150 do
    reset();local ids={"a","b","p","q","h","x"}
    for i=1,12 do if math.random()<.8 then put(i,ids[math.random(#ids)],1) end end
    old=totals();S.Start();finish();preserve(old)
end
reset();capacity[1]=4;families[1]=32;put(4,"h",2,1);put(6,"a");old=totals();S.Start();finish();preserve(old)
for _,item in pairs(bags[1]) do assert(item.id=="h") end
reset();put(1,"a");combat=true;S.Start();assert(not S.IsRunning() and ops==0)
reset();put(1,"a");cursor={id="p",n=1};S.Start();assert(not S.IsRunning() and ops==0 and cursor.id=="p")
reset();put(1,"a");locked=true;S.Start();assert(not S.IsRunning() and ops==0)
reset();put(1,"a");unloaded=true;S.Start();assert(not S.IsRunning() and ops==0)
reset();put(1,"q");put(2,"a");S.Start();combat=true;tick();assert(not S.IsRunning() and ops==0)
assert(not S.Schema.Clear(d,12));assert(S.Schema.Swap(d,12,8));assert(S.Schema.Resize(d,8))
print("PASS: 150 randomized inventories, custom rules, stacks, skip, special bags, safety")
