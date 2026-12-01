const fengari = require('fengari'); const {lua, lauxlib, lualib, to_luastring} = fengari; const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const W = '/home/claude/Wayfarer/';
['Core.lua','UI.lua'].forEach((f,i)=>{ lua.lua_pushstring(L,to_luastring(fs.readFileSync(W+f,'utf8'))); lua.lua_setglobal(L,to_luastring('SRC'+i)); });
const src = `
unpack = unpack or table.unpack; loadstring = loadstring or load
local function widget()
  local w = { scripts = {} }
  return setmetatable(w, { __index = function(t, k)
    if k == "SetText" then return function(self, v) self._text = v end end
    if k == "GetText" then return function(self) return self._text end end
    if k == "GetStringHeight" then return function(self) return 12 end end
    if k == "GetWidth" then return function() return 310 end end
    if k == "SetScript" then return function(self, n, fn) self.scripts[n] = fn end end
    if k == "CreateFontString" or k == "CreateTexture" then return function() return widget() end end
    if k == "Show" then return function(self) self._shown = true end end
    if k == "Hide" then return function(self) self._shown = false end end
    return function() end
  end })
end
function CreateFrame() return widget() end
SlashCmdList = {}; C_Timer = { After = function() end }
function GetTime() return 0 end
function IsInInstance() return false end
function date() return "" end
function UnitLevel() return 10 end
C_QuestLog = {}
local WF = {}
for i = 0, 1 do local c, e = loadstring(_G["SRC" .. i], "f" .. i); if not c then error(e) end; c("Wayfarer", WF) end
WF.safe = function(fn) return fn end
WF.char = {}; WF.manual = {}; WF.db = {}
local f = widget(); f.title = widget(); f.sub = widget(); f.chapter = widget()
f.rows = {}; f.titleBtn = false; WF.frame = f
local skipped, marked = 0, nil
function WF:Skip() skipped = skipped + 1 end
function WF:MarkStep(i) marked = i end
function WF:Route() return nil end
function WF:ClearRoute() end
function WF:ObjectiveStep(line) return line:find('Western', 1, true) and 9 or nil end
function WF:AlsoHereList() return { { index = 7, name = "Other Quest", lines = "Wolves slain: 2/8" } } end
local sub = "Eastern pylon: 0/1\\n|cff55dd55Mana Sieve: 1/1|r\\nWestern pylon: 0/1"
function WF:UpdateText() f.sub:SetText(sub); self:RenderLines("G:1", true, true) end
WF:UpdateText()
local function dump(tag) local t = {} for i, r in ipairs(f.rows) do if r._shown then t[#t + 1] = tostring(r.text._text) end end print(tag .. ": " .. table.concat(t, " || ")) end
dump("start"); print("rowsH", f.rowsH)
f.rows[1].scripts.OnClick(f.rows[1]); dump("ticked eastern"); print("skipped", skipped)
f.rows[1].scripts.OnClick(f.rows[1]); dump("unticked eastern")
f.rows[5].scripts.OnClick(f.rows[5]); print("clicked other quest heading -> marked step", marked)
f.rows[4].scripts.OnClick(f.rows[4]); print("label click does nothing, skipped", skipped)
f.rows[3].scripts.OnClick(f.rows[3]); print("clicked the Western line -> its own step marked", marked)
f.titleBtn.scripts.OnClick(f.titleBtn); print("title click -> step completed, skipped", skipped, "live", f.titleBtn.live)
`;
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
