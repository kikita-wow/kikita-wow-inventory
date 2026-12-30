-- Exercise the bundled fallback without loading the KikitaWoWUI addon.
local root=arg[1]
local frames,regions={},{}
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
function CreateFrame(_,name,parent)
    local f=object(parent,frames)
    if name then _G[name]=f;f.name=name end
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
KikitaWoWSort={version="0.1.0",Print=noop}
assert(not KikitaUI)
assert(loadfile(root.."Lib/UI.lua"))("KikitaWoWInventory")
assert(KikitaUI.apiVersion==1 and KikitaUI.IsNative())
assert(loadfile(root.."Config.lua"))()
assert(loadfile(root.."Settings.lua"))()
local S=KikitaWoWSort
local function find(text)
    for _,f in ipairs(frames) do if f.text==text then return f end end
    error("Missing control: "..text)
end
local function click(f) signal(f,"OnClick","LeftButton") end
S.OpenSettings()
local window=KikitaWoWSortWindow
local key=find("Клавиша K")
local count=#frames
S.OpenSettings()
assert(window:IsShown() and #frames==count,"Repeated open creates frames")
click(key)
assert(key.keyboard,"Capture did not start")
signal(key,"OnKeyDown","X")
assert(not key.keyboard and keys.X=="JUMP","Capture changed binding before apply")
local conflict=false
for _,region in ipairs(regions) do
    if region.text and region.text:find("Занято: JUMP",1,true) then conflict=true end
end
assert(conflict,"Conflict was not shown")
click(key);signal(key,"OnKeyDown","ESCAPE")
assert(not key.keyboard and key.text=="Клавиша X","Escape did not cancel capture")
click(key);window:Hide()
assert(not key.keyboard,"Hiding left keyboard capture active")
S.OpenSettings()
assert(#frames==count and key.text=="Клавиша K" and keys.X=="JUMP","Closed draft was retained")
click(key);signal(key,"OnKeyDown","X")
click(find("Применить"))
assert(keys.X=="KIKITA_WOW_SORT" and not keys.K,"Apply did not assign binding")
click(key);combat=true;signal(key,"OnEvent","PLAYER_REGEN_DISABLED")
assert(not key.keyboard,"Combat left keyboard capture active")
print("PASS: bundled native UI, draft, conflict, capture cancellation and frame reuse")
