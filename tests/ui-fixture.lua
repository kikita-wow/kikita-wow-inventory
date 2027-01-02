-- Exercise the bundled fallback without loading the KikitaWoWUI addon.
local root=arg[1]
frames,regions={},{}
local methods={}
local function noop() end
local meta={__index=function(_,key)
    if methods[key] then return methods[key] end
    if key:match("^[A-Z]") then return noop end
end}
local function object(parent,list)
    local f=setmetatable({parent=parent,shown=true,scripts={},hooks={},children={}},meta)
    if parent then parent.children[#parent.children+1]=f end
    list[#list+1]=f
    return f
end
function CreateFrame(_,name,parent,template)
    local f=object(parent,frames)
    if name then _G[name]=f;f.name=name end
    if template=="ContainerFrameItemButtonTemplate" then
        _G[name.."IconQuestTexture"]=object(f,regions)
        _G[name.."Cooldown"]=object(f,regions)
    end
    return f
end
function methods:SetScript(name,fn) self.scripts[name]=fn end
function methods:HookScript(name,fn)
    self.hooks[name]=self.hooks[name] or {}
    table.insert(self.hooks[name],fn)
end
local function signal(f,event,...)
    if f.scripts[event] then f.scripts[event](f,...) end
    for _,fn in ipairs(f.hooks[event] or {}) do fn(f,...) end
end
local function visibility(f,event)
    for _,child in ipairs(f.children) do if child.shown then visibility(child,event) end end
    signal(f,event)
end
function methods:IsShown() return self.shown and (not self.parent or self.parent:IsShown()) end
function methods:Hide()
    local visible=self:IsShown()
    self.shown=false
    if visible then visibility(self,"OnHide") end
end
function methods:Show()
    local visible=self:IsShown()
    self.shown=true
    if not visible and self:IsShown() then visibility(self,"OnShow") end
end
function methods:CreateAnimationGroup() return object(self,regions) end
function methods:CreateAnimation() return object(self,regions) end
function methods:CreateTexture() return object(self,regions) end
function methods:CreateFontString() return object(self,regions) end
function methods:GetFont() return "Font",12,"" end
function methods:GetFrameLevel() return 1 end
function methods:GetStringWidth() return 40 end
function methods:SetText(text) self.text=text end
function methods:EnableKeyboard(value) self.keyboard=value end
function methods:Enable() self.enabled=true end
function methods:Disable() self.enabled=false end
UIParent=CreateFrame("Frame","UIParent")
UISpecialFrames={}
local combat=false
function InCombatLockdown() return combat end
function GetTime() return 0 end
function IsAltKeyDown() return false end
function IsControlKeyDown() return false end
function IsShiftKeyDown() return false end
function CloseDropDownMenus() end
local keys={K="KIKITA_WOW_SORT",X="JUMP"}
function GetBindingKey(action)
    local result={}
    for key,command in pairs(keys) do if command==action then result[#result+1]=key end end
    table.sort(result);return unpack(result)
end
function GetBindingAction(key) return keys[key] or "" end
function GetBindingText(key) return key end
function GetCurrentBindingSet() return 1 end
function SetBinding(key,command) keys[key]=command;return true end
function SaveBindings() end

function GetLocale() return "enUS" end
SlashCmdList={};tinsert=table.insert
function UIDropDownMenu_SetWidth() end
function UIDropDownMenu_Initialize() end
function UIDropDownMenu_SetText() end
function GetBindingText(k) return k end
function GetCursorInfo() end
function CursorHasItem() return false end
function GetAuctionItemClasses() return "Consumable","Container","Weapon" end
function GetAuctionItemSubClasses() return "One","Two" end
function GetContainerNumSlots(b) return b==0 and 8 or 0 end
function GetContainerNumFreeSlots(b) return 0,0 end
function GetContainerItemInfo() end
function GetContainerItemQuestInfo() end
function IsAddOnLoaded() return false end
function PlaySound() end
function CanOpenPanels() return true end
function methods:GetName() return self.name end
function methods:GetParent() return self.parent end
function methods:SetID(v) self.id=v end
function methods:GetID() return self.id end
function methods:GetHeight() return self.height or 768 end
function methods:GetWidth() return self.width or 1024 end
function methods:SetWidth(v) self.width=v end
function methods:SetHeight(v) self.height=v end
function methods:SetSize(w,h) self.width=w;self.height=h end
function methods:GetText() return self.text or "" end
function methods:SetPoint(...) self.point={...} end
function methods:GetPoint() return "CENTER",UIParent,"CENTER",0,0 end
function methods:GetEffectiveScale() return 1 end
function methods:GetLeft() return 0 end
function methods:GetBottom() return 0 end
function methods:GetRight() return 100 end
function methods:GetScript(k) return self.scripts[k] end
function methods:LockHighlight() end
function methods:UnlockHighlight() end
function methods:SetChecked(v) self.checked=v end
function methods:ClearFocus() end
function methods:Raise() end
function methods:Enable() end
function methods:Disable() end
function methods:RegisterEvent() end
function methods:Show() local was=self.shown;self.shown=true;if not was then signal(self,"OnShow") end end
function methods:Hide() local was=self.shown;self.shown=false;if was then signal(self,"OnHide") end end
function SetItemButtonTexture() end
function SetItemButtonCount() end
function SetItemButtonDesaturated() end
function ContainerFrame_UpdateCooldown() end
GameTooltip=CreateFrame("GameTooltip")
DEFAULT_CHAT_FRAME={AddMessage=function() end}
ns={}
function loadLib()
    for _,f in ipairs({"Locale","Locale-enUS","Locale-ruRU","UI"}) do assert(loadfile(arg[1].."Lib/"..f..".lua"))() end
end
function loadAddon()
    local root=arg[1]
    for _,f in ipairs({"enUS","ruRU"}) do assert(loadfile(root.."Locales/"..f..".lua"))("KikitaWoWInventory",ns) end
    for _,f in ipairs({"Bootstrap","Schema","Categories","Planner","Config","SettingsData","Diagnostics","Sort","Bags","SchemaView","Window","Options","Inventory"}) do
        assert(loadfile(root..f..".lua"))("KikitaWoWInventory",ns)
    end
end
