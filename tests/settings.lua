-- Settings transactions and draft lifetime, with WoW and KikitaUI controls stubbed.
local root=arg and arg[1] or 'KikitaWoWInventory/'
local checks=0
local function check(value,message) assert(value,message);checks=checks+1 end
local methods={}
local function frame()
    return setmetatable({scripts={},shown=false},{__index=methods})
end
function methods:SetPoint() end
function methods:SetWidth() end
function methods:SetJustifyH() end
function methods:SetText(text) self.text=text end
function methods:SetScript(name,fn) self.scripts[name]=fn end
function methods:HookScript(name,fn) self.scripts[name]=fn end
function methods:RegisterEvent() end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false;if self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:IsShown() return self.shown end
function methods:Raise() self.raised=(self.raised or 0)+1 end
function methods:Enable() self.enabled=true end
function methods:Disable() self.enabled=false end
function methods:SetValue(v) self.value=v end
function methods:CancelCapture() self.capturing=false end
local controls={}
KikitaUI={apiVersion=1,
    Frame=function() return frame() end,
    Dialog=function(name) local f=frame();_G[name]=f;return f end,
    Label=function(_,text) local f=frame();f.text=text;return f end,
    Button=function(_,opts)
        local f=frame();f.text=opts.label;f.scripts.OnClick=opts.onClick
        controls[opts.label]=f;return f
    end,
    Keybind=function(_,_,change)
        local f=frame();f.change=change;controls.key=f;return f
    end,
    Slider=function(_,_,_,_,_,_,_,change)
        local f=frame();f.change=change;controls.columns=f;return f
    end,
}
local keys={K='KIKITA_WOW_SORT',X='JUMP'}
local bindingSet,combat=1,false
function GetBindingKey(action)
    local result={}
    for key,command in pairs(keys) do if command==action then result[#result+1]=key end end
    table.sort(result);return unpack(result)
end
function GetBindingAction(key) return keys[key] or '' end
function GetBindingText(key) return key end
function GetCurrentBindingSet() return bindingSet end
function InCombatLockdown() return combat end
function SetBinding(key,command) keys[key]=command;return true end
local saves=0
function SaveBindings() saves=saves+1 end
local printed
KikitaWoWSort={version='0.1.0',Print=function(text) printed=text end}
local S=KikitaWoWSort
assert(loadfile(root..'Config.lua'))()
assert(loadfile(root..'Settings.lua'))()
S.OpenSettings()
local window=KikitaWoWSortWindow
check(window:IsShown() and controls.columns.value==10 and controls.key.value=='K','initial draft')
S.OpenSettings()
check(window:IsShown() and window.raised==2,'reopen raises without closing')
controls.columns.change(14);controls.key.change('X')
check(S.GetViewSettings().columns==10 and keys.X=='JUMP','draft has no side effects')
check(controls['Применить'].enabled,'draft enables apply')
window:Hide();S.OpenSettings()
check(controls.columns.value==10 and controls.key.value=='K' and keys.X=='JUMP','close discards draft')
controls.columns.change(12);controls.key.change('X')
controls['Применить'].scripts.OnClick()
check(S.GetViewSettings().columns==12 and keys.X=='KIKITA_WOW_SORT' and not keys.K,'apply writes settings and binding')
check(KikitaWoWInventoryDB.scale==1 and saves==1,'scale retained and binding saved')
local exported=S.ExportSettings()
check(exported.columns==12 and exported.scale==1 and exported.keys[1]=='X','export compatibility')
local plan=assert(S.PrepareImport({columns=16,scale=1.2,keys={'K'}},2))
check(S.GetViewSettings().columns==12 and keys.X=='KIKITA_WOW_SORT','prepare is read-only')
check(plan.apply() and S.GetViewSettings().scale==1.2 and keys.K=='KIKITA_WOW_SORT','import applies')
check(plan.rollback() and S.GetViewSettings().columns==12 and keys.X=='KIKITA_WOW_SORT','rollback restores')
local old=assert(S.PrepareImport({keys={'K'}},1))
check(old.apply() and S.GetViewSettings().columns==12 and S.GetViewSettings().scale==1,'schema 1 preserves view')
check(old.rollback(),'schema 1 rollback')
check(not S.PrepareImport({keys={}},3),'future schema rejected')
plan=assert(S.PrepareImport({columns=11,scale=1,keys={'X'}},2))
bindingSet=2
check(not plan.apply(),'binding set change rejected')
bindingSet=1
plan=assert(S.PrepareImport({columns=11,scale=1,keys={'X'}},2))
keys.X='OTHER'
check(not plan.apply() and keys.X=='OTHER','changed conflict rejected')
controls.key.change('X');combat=true;S.RefreshSettings()
check(not controls['Применить'].enabled,'combat disables apply')
combat=false
controls['Снять'].scripts.OnClick()
controls['Применить'].scripts.OnClick()
check(not keys.K and keys.X=='OTHER','clear removes only own binding')
print('PASS: '..checks..' settings draft and transaction checks')
