-- Run with Lua 5.1, or fengari from the workspace tooling.
local root=arg and arg[1] or 'outputs/kikita-wow-inventory/KikitaWoWInventory/'
local checks=0
local function check(value,message) assert(value,message); checks=checks+1 end
local frames={}
local methods={}
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:RegisterEvent() end
function methods:SetOwner() end
function methods:ClearLines() end
function methods:SetBagItem() end
function methods:NumLines() return 0 end
function methods:Hide() end
function CreateFrame(_,name) local f=setmetatable({scripts={}},{__index=methods}); if name then _G[name]=f end; frames[#frames+1]=f; return f end
KikitaUI={apiVersion=1,Frame=CreateFrame}
UIParent={}; SlashCmdList={}; DEFAULT_CHAT_FRAME={AddMessage=function() end}
local bags,capacity,families,clock,cursor,combat,locks,operations,fail,unloaded
local catalog={
    a={name='Alpha',kind='Armor',subkind='Cloth',quality=2,max=20},
    b={name='Beta',kind='Consumable',subkind='Potion',quality=1,max=20},
    c={name='Gamma',kind='Quest',subkind='',quality=1,max=20,quest=true},
    h={name='Herb',kind='Trade',subkind='Herb',quality=1,max=20},
}
local function item(id,count) return {id=id,count=count or 1} end
function GetTime() return clock end
function InCombatLockdown() return combat end
function CursorHasItem() return cursor~=nil end
function GetCursorInfo() if cursor then return 'item',cursor.id end end
function GetContainerNumSlots(bag) return capacity[bag] or 0 end
function GetContainerNumFreeSlots(bag) return 0,families[bag] or 0 end
function GetContainerItemInfo(bag,slot)
    local i=bags[bag] and bags[bag][slot]
    if i then return 1,i.count,locks and clock<locks,catalog[i.id].quality,nil,nil,i.id end
end
function GetItemInfo(link)
    if unloaded then return end
    local i=catalog[link]; return i.name,link,i.quality,1,1,i.kind,i.subkind
end
function GetContainerItemQuestInfo(bag,slot)
    local i=bags[bag] and bags[bag][slot]; return i and catalog[i.id].quest
end
function PickupContainerItem(bag,slot)
    operations=operations+1
    if fail then return end
    local old=bags[bag][slot]
    if cursor and old and old.id==cursor.id and old.count<catalog[old.id].max then
        local transfer=math.min(cursor.count,catalog[old.id].max-old.count)
        old.count=old.count+transfer; cursor.count=cursor.count-transfer
        if cursor.count==0 then cursor=nil end
    else bags[bag][slot],cursor=cursor,old end
end
assert(loadfile(root..'Sort.lua'))()
local S=KikitaWoWSort
local function reset()
    bags={[0]={},[1]={},[2]={},[3]={},[4]={}}; capacity={[0]=12}; families={}; clock=0
    cursor=nil; combat=false; locks=nil; operations=0; fail=false; unloaded=false
end
local function tick()
    clock=clock+.15
    if KikitaWoWSortEvents.scripts.OnUpdate then KikitaWoWSortEvents.scripts.OnUpdate(KikitaWoWSortEvents,.15) end
end
local function finish()
    for _=1,700 do if not S.IsRunning() then break end; tick() end
    check(not S.IsRunning(),'bounded completion')
end
local function totals()
    local result={}
    for _,bag in pairs(bags) do for _,i in pairs(bag) do result[i.id]=(result[i.id] or 0)+i.count end end
    return result
end
local function preserved(before)
    local after=totals()
    for id,count in pairs(before) do check(after[id]==count,'item conservation '..id) end
    for id,count in pairs(after) do check(before[id]==count,'no new items '..id) end
    check(not cursor,'empty cursor')
end
reset(); bags[0]={[1]=item('c'),[3]=item('b',4),[4]=item('a',7),[8]=item('a',13),[11]=item('b',19)}
local before=totals(); S.Start(); finish(); preserved(before)
check(bags[0][12] and bags[0][12].id=='c','quest at end')
check(not S.NextMove(S.Snapshot()),'sorted result is stable')
-- Random permutations, duplicate stacks and free slots.
math.randomseed(12345)
for run=1,100 do
    reset()
    local ids={'a','b','c'}
    for slot=1,12 do if math.random()<.75 then bags[0][slot]=item(ids[math.random(3)],math.random(20)) end end
    before=totals(); S.Start(); finish(); preserved(before)
    check(not S.NextMove(S.Snapshot()),'random result sorted '..run)
end
reset(); capacity[1]=4; families[1]=32; bags[1]={[4]=item('h',9)}; bags[0]={[6]=item('a')}
before=totals(); S.Start(); finish(); preserved(before)
check(bags[1][1] and bags[1][1].id=='h','special bag stays separate')
reset(); bags[0]={[1]=item('b'),[2]=item('a')}; combat=true; S.Start()
check(not S.IsRunning() and operations==0,'no sorting in combat')
reset(); bags[0]={[1]=item('b'),[2]=item('a')}; cursor=item('h'); S.Start()
check(not S.IsRunning() and operations==0 and cursor.id=='h','does not touch user cursor')
reset(); bags[0]={[1]=item('b'),[2]=item('a')}; locks=1; S.Start(); tick()
check(operations==0,'waits for locked slots'); finish(); check(operations>0,'continues after unlock')
reset(); bags[0]={[1]=item('b'),[2]=item('a')}; locks=100; S.Start(); finish()
check(operations==0,'persistent lock times out without moving items')
reset(); bags[0]={[1]=item('b'),[2]=item('a')}; unloaded=true; S.Start(); finish()
check(operations==0,'unknown item metadata does not mutate inventory')
reset(); bags[0]={[1]=item('b'),[2]=item('a')}; fail=true; before=totals(); S.Start(); finish(); preserved(before)
reset(); bags[0]={[1]=item('b'),[2]=item('a')}; S.Start(); combat=true
KikitaWoWSortEvents.scripts.OnEvent(); check(not S.IsRunning() and operations==0,'combat event interrupts')
reset(); S.Start(); S.Start(); check(not S.IsRunning(),'repeated binding stops sorting')
print('PASS: '..checks..' sort checks, including 100 randomized inventories')
