local root=arg[1]
local keys={K="KIKITA_WOW_SORT",X="JUMP"}
function GetBindingKey(action) local r={};for k,v in pairs(keys) do if v==action then r[#r+1]=k end end;table.sort(r);return unpack(r) end
function GetBindingAction(k) return keys[k] or "" end
function GetCurrentBindingSet() return 1 end
function InCombatLockdown() return false end
function SetBinding(k,v) keys[k]=v;return true end
function SaveBindings() end
KikitaUI={apiVersion=1};SlashCmdList={}
for _,f in ipairs({"Bootstrap","Schema","Config","SettingsData"}) do assert(loadfile(root..f..".lua"))() end
local S=KikitaWoWSort
KikitaWoWInventoryDB={schema=1,columns=12,scale=1.1}
S.LoadInventorySettings();assert(S.GetSettings().columns==12)
local plan=assert(S.PrepareImport({keys={"X"}},1));assert(keys.X=="JUMP")
assert(plan.apply() and keys.X=="KIKITA_WOW_SORT" and not keys.K)
assert(plan.rollback() and keys.X=="JUMP" and keys.K=="KIKITA_WOW_SORT" and KikitaWoWInventoryDB.schema==1)
plan=assert(S.PrepareImport({columns=14,scale=1.2,keys={"X"}},2))
keys.X="OTHER";assert(not plan.apply());keys.X="JUMP"
local d=S.GetSettings();plan=assert(S.PrepareImport(d,3));d.columns=15;assert(not plan.apply())
assert(not S.PrepareImport({keys={}},4))
local invalid=S.GetSettings();invalid.slots[2]={kind="other",sort="name_asc",stack=true};assert(not S.Schema.Validate(invalid))
KikitaWoWInventoryDB={schema=99};S.LoadInventorySettings();assert(not S.CanSaveInventorySettings())
print("PASS: migration 1/2/3, binding conflicts, rollback, stale data, future schema")
