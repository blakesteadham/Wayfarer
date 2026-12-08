// Flight map arrow: picks the right flight master and finds its button.
const fengari = require('fengari');
const {lua, lauxlib, lualib, to_luastring} = fengari;
const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const W = '/home/claude/Wayfarer/';
const set = (k, v) => { lua.lua_pushstring(L, to_luastring(v)); lua.lua_setglobal(L, to_luastring(k)); };
set('SRC_CORE', fs.readFileSync(W + 'Core.lua', 'utf8'));
set('SRC_UI', fs.readFileSync(W + 'UI.lua', 'utf8'));
const src = `
loadstring = loadstring or load
local function dummyObj()
  local o = {}
  return setmetatable(o, { __index = function(t, k) return function() return dummyObj() end end })
end
local made = {}
function CreateFrame(kind, name, parent, tmpl)
  local f = { shown = false, points = {} }
  f.CreateTexture = function() return dummyObj() end
  f.CreateFontString = function() local fs = dummyObj() fs.SetText = function(_, t) f.text = t end return fs end
  f.SetPoint = function(self, a, rel, b, x, y) self.rel = rel end
  f.Show = function(self) self.shown = true end
  f.Hide = function(self) self.shown = false end
  f.IsShown = function(self) return self.shown end
  f.SetScript = function() end
  setmetatable(f, { __index = function() return function() return dummyObj() end end })
  made[#made + 1] = f
  return f
end
UIParent = CreateFrame()
Enum = { FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 } }
C_Timer = { After = function(_, fn) fn() end, NewTicker = function() end }
SlashCmdList = {}
function GetTime() return 1 end
function IsInInstance() return false end
function date() return "" end
function UnitLevel() return 60 end
function UnitRace() return "Dwarf", "Dwarf" end
function UnitClass() return "WARRIOR", "WARRIOR" end
function UnitFactionGroup() return "Alliance" end
function UnitName() return "T" end
function GetRealmName() return "R" end
function GetTaxiMapID() return 1415 end
C_Map = { GetBestMapForUnit = function() return 1 end, GetAreaInfo = function() return "A" end }
C_QuestLog = {}
local WF = {}
assert(loadstring(SRC_CORE, "Core"))("Wayfarer", WF)
assert(loadstring(SRC_UI, "UI"))("Wayfarer", WF)
local said = {}
function WF:Print(m) said[#said + 1] = m end
-- world: map 1415 spans 10000 x 10000 yards; you stand at 10%,10%
function WF:ToWorld(map, x, y) return 1, x * 10000, y * 10000 end
function WF:PlayerWorld() return 1, 1000, 1000 end
local function node(id, slot, name, x, y, state)
  return { nodeID = id, slotIndex = slot, name = name, state = state, position = { GetXY = function() return x, y end } }
end
C_TaxiMap = { GetAllTaxiNodes = function() return {
  node(1, 1, "Ironforge", 0.1, 0.1, 0),
  node(2, 2, "Chillwind Camp", 0.5, 0.5, 1),
  node(3, 3, "Light's Hope Chapel", 0.85, 0.2, 1),
  node(4, 4, "Far Unknown", 0.86, 0.21, 2),
} end }
for i = 1, 4 do _G["TaxiButton" .. i] = { IsVisible = function() return true end, id = i } end
local function run(label, routeGoal, land)
  said = {}
  function WF:Route() return routeGoal and { routeGoal } or nil end
  WF.travel = land and { land = land } or nil
  WF:TaxiPointer(true)
  local mark
  for _, f in ipairs(made) do if f.pin then mark = f end end
  io.write(label .. ": chat=" .. tostring(said[1]) .. " marked button=" .. tostring(mark and mark.shown and mark.pin and mark.pin.id) .. "\\n")
  if mark then mark.shown = false mark.pin = nil end
end
run("route chose Light's Hope", { 1415, 0.84, 0.22 }, { c = 1, n = 8500, w = 2000 })
run("no landing chosen, goal far east", { 1415, 0.84, 0.22 }, nil)
run("goal near you: no flight", { 1415, 0.12, 0.11 }, nil)
run("no route", nil, nil)
WF:TaxiPointer(false)
`;
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
