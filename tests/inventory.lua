-- Lua 5.1. Tests our UI wiring; template behavior is supplied by WoW, not reimplemented.
local root=arg and arg[1] or 'outputs/kikita-wow-inventory/KikitaWoWInventory/'
local checks=0
local function check(ok,why) assert(ok,why);checks=checks+1 end
local frames={}
local methods={}
local function object(name,parent)
    local f=setmetatable({name=name,parent=parent,scripts={},shown=true,id=0,width=1024,height=768}, {__index=methods})
    if name then _G[name]=f end;return f
end
function methods:SetScript(event,fn) self.scripts[event]=fn end
function methods:GetScript(event) return self.scripts[event] end
function methods:RegisterEvent(event) self.events=self.events or {};self.events[event]=true end
function methods:Show() local was=self.shown;self.shown=true;if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide() local was=self.shown;self.shown=false;if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:IsShown() return self.shown and (not self.parent or self.parent:IsShown()) end
function methods:SetID(id) self.id=id end
function methods:GetID() return self.id end
function methods:GetName() return self.name end
function methods:GetParent() return self.parent end
function methods:SetWidth(n) self.width=n end
function methods:SetHeight(n) self.height=n end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:SetPoint(...) self.point={...} end
function methods:GetPoint() return 'CENTER',UIParent,'CENTER',15,20 end
function methods:SetText(s) self.text=s end
function methods:SetScale(s) self.scale=s end
function methods:SetChecked(s) self.checked=s end
function methods:SetTexture(s) self.texture=s end
function methods:SetOwner(o) self.owner=o end
function methods:GetOwner() return self.owner end
function methods:CreateTexture() return object() end
function methods:CreateFontString() return object() end
local function nop() end
for _,name in ipairs({'ClearAllPoints','SetAllPoints','SetFrameStrata','SetMovable','SetClampedToScreen','EnableMouse','SetBackdrop','SetBackdropColor','RegisterForDrag','SetNormalTexture','SetHighlightTexture','StartMoving','StopMovingOrSizing','Raise'}) do methods[name]=nop end
local nativeCalls={}
local function native(self)
    nativeCalls[#nativeCalls+1]={self:GetParent():GetID(),self:GetID()}
end
function CreateFrame(kind,name,parent,template)
    local f=object(name,parent);frames[#frames+1]=f
    if template=='ContainerFrameItemButtonTemplate' then
        f:Hide();object(name..'IconQuestTexture');object(name..'Cooldown')
        f.UpdateTooltip=native
        for _,event in ipairs({'OnClick','OnDragStart','OnReceiveDrag'}) do f:SetScript(event,native) end
    end
    return f
end
KikitaUI={apiVersion=1,Frame=CreateFrame}
UIParent=object();GameTooltip=object();UISpecialFrames={};SlashCmdList={};tinsert=table.insert
MainMenuBarBackpackButton=object();for i=0,3 do _G['CharacterBag'..i..'Slot']=object() end
BankFrame=object();BankFrame:Hide()
local sizes={[0]=16,[1]=8,[2]=4,[3]=0,[4]=0}
local items={['0:1']={texture='a',count=3,locked=true},['1:8']={texture='b',count=1,quest=true}}
function GetContainerNumSlots(bag) return sizes[bag] or 0 end
function GetContainerNumFreeSlots(bag) local free=sizes[bag] or 0;for slot=1,free do if items[bag..':'..slot] then free=free-1 end end;return free,0 end
function GetContainerItemInfo(bag,slot) local i=items[bag..':'..slot];if i then return i.texture,i.count,i.locked,1 end end
function GetContainerItemQuestInfo(bag,slot) local i=items[bag..':'..slot];return i and i.quest end
function SetItemButtonTexture(b,t) b.texture=t end
function SetItemButtonCount(b,n) b.count=n end
function SetItemButtonDesaturated(b,locked) b.locked=locked end
function ContainerFrame_UpdateCooldown(bag,b) b.cooldownBag=bag end
TEXTURE_ITEM_QUEST_BANG='bang';TEXTURE_ITEM_QUEST_BORDER='border'
PlaySound=nop
function CanOpenPanels() return true end
function IsOptionFrameOpen() return false end
local conflicting=true
function IsAddOnLoaded(name) return name=='Bagnon' and conflicting end
local forwarded={}
for _,name in ipairs({'OpenBag','CloseBag','ToggleBag','OpenBackpack','CloseBackpack','ToggleBackpack','OpenAllBags','CloseAllBags'}) do
    local key=name;_G[name]=function(id) forwarded[#forwarded+1]={key,id} end
end
local running=false
KikitaWoWSort={Print=nop,OpenSettings=function() nativeCalls.settings=(nativeCalls.settings or 0)+1 end,
    IsRunning=function()return running end,Stop=function()running=false end,Start=function()running=not running end}
local S=KikitaWoWSort
assert(loadfile(root..'Config.lua'))()
check(S.GetViewSettings().columns==10,'safe defaults')
check(not S.SaveViewSettings({columns=3,scale=1}),'reject invalid columns')
check(not S.SaveViewSettings({columns=10,scale=0/0}),'reject NaN scale')
check(KikitaWoWInventoryDB==nil,'validation does not create DB')
KikitaWoWInventoryDB={schema=99,columns=14,scale=1.1}
S.LoadInventorySettings()
check(not S.SaveViewSettings({columns=10,scale=1}),'future saved scheme is read only')
check(KikitaWoWInventoryDB.schema==99 and KikitaWoWInventoryDB.columns==14,'future DB preserved')
KikitaWoWInventoryDB={schema=1,columns=12,scale=1.1}
assert(loadfile(root..'Config.lua'))();S.LoadInventorySettings()
check(S.GetViewSettings().columns==12,'existing account settings loaded')
local oldToggle=ToggleBackpack
assert(loadfile(root..'Inventory.lua'))()
local events=frames[#frames]
events.scripts.OnEvent(events,'PLAYER_LOGIN')
check(ToggleBackpack==oldToggle,'conflicting bag addon keeps ownership')
conflicting=false;S.InstallBagCommands()
check(ToggleBackpack~=oldToggle,'standalone bag commands installed')
ToggleBackpack()
local f=KikitaWoWInventoryWindow
check(f and f:IsShown(),'native bag key opens unified window')
local shown=0
for bag=0,4 do for slot=1,sizes[bag] or 0 do
    local b=_G['KikitaWoWInventoryBag'..bag..'Item'..slot]
    check(b and b:IsShown() and b:GetID()==slot and b:GetParent():GetID()==bag,'real bag and slot preserved')
    shown=shown+1
end end
check(shown==28,'all five containers represented once')
check(KikitaWoWInventoryBag0Item1.count==3 and KikitaWoWInventoryBag0Item1.locked,'stack count and lock displayed')
check(KikitaWoWInventoryBag1Item8IconQuestTexture.texture=='border','quest overlay displayed')
check(MainMenuBarBackpackButton.checked,'native backpack button highlighted')
local b=KikitaWoWInventoryBag1Item8
running=true;b.scripts.OnClick(b,'RightButton')
check(not running and nativeCalls[#nativeCalls][1]==1 and nativeCalls[#nativeCalls][2]==8,'manual click stops sorting and invokes native handler at real slot')
b.scripts.OnDragStart(b);b.scripts.OnReceiveDrag(b)
check(#nativeCalls==3,'drag and receive handlers retained')
local gear=KikitaWoWInventorySettingsButton
gear.scripts.OnClick(gear)
check(nativeCalls.settings==1,'gear opens addon-owned settings')
KikitaWoWInventorySortButton.scripts.OnClick()
check(running,'sort button starts embedded sorter')
KikitaWoWInventorySortButton.scripts.OnClick()
check(not running,'sort button stops sorter')
sizes[1]=2;events.scripts.OnEvent(events,'BAG_UPDATE',1)
check(events.scripts.OnUpdate,'updates scheduled after inventory events')
events.scripts.OnUpdate(events)
check(events.scripts.OnUpdate==nil,'no persistent per-frame polling')
check(not b:IsShown(),'removed slots hidden after bag shrinks')
items['0:1']=nil;S.RefreshInventory()
check(KikitaWoWInventoryBag0Item1.texture==nil and not KikitaWoWInventoryBag0Item1.hasItem,'emptied slot cleared')
local before=#forwarded;ToggleBag(5)
check(forwarded[#forwarded][1]=='ToggleBag' and forwarded[#forwarded][2]==5 and #forwarded==before+1,'bank bag delegates unchanged')
ToggleBackpack();check(not f:IsShown(),'second bag key closes window')
check(not MainMenuBarBackpackButton.checked,'backpack highlight cleared')
OpenBag(2);check(f:IsShown(),'individual equipped bag opens unified inventory')
OpenAllBags(true);check(f:IsShown(),'forced open does not toggle closed')
OpenAllBags();check(not f:IsShown(),'all bags toggle closes unified inventory')
BankFrame:Show();before=#forwarded;OpenAllBags(true)
check(#forwarded==before+7 and forwarded[#forwarded][2]==11,'bank bag windows stay native')
CloseAllBags();check(not f:IsShown() and forwarded[#forwarded][1]=='CloseAllBags','native close all retained')
SlashCmdList.KIKITAINVENTORY('');check(f:IsShown(),'own slash opens inventory without center')
running=true;f:Hide();check(not running,'closing window cancels active sort')
check(S.SaveViewSettings({columns=16,scale=1.3}),'view configuration saved')
S.OpenInventory();check(f:GetWidth()==676,'column count changes layout')
UIParent.height=300;S.RefreshInventory();check(f.scale<1.3,'window fits short screen')
check(KikitaWoWInventory==S,'Inventory public entry point')
print('PASS: '..checks..' Inventory checks: standalone UI, item identity, native actions, bag commands, settings and migrations')
