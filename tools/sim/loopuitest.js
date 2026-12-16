// Gathering loop drawing: the whole line on the world map and the minimap,
// gold ahead of you and blue behind, and the arrow's distance text.
//   node loopuitest.js [zone=616] [x,y=40,60]
const fengari = require('fengari');
const {lua, lauxlib, lualib, to_luastring} = fengari;
const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const W = '/home/claude/Wayfarer/';
const set = (k, v) => { lua.lua_pushstring(L, to_luastring(v)); lua.lua_setglobal(L, to_luastring(k)); };
['Core.lua', 'UI.lua', 'Nav.lua', 'Data/Quests.lua', 'Guides/Farm.lua'].forEach((f, i) => set('SRC' + i, fs.readFileSync(W + f, 'utf8')));
set('ZONE', process.argv[2] || '616'); set('POS', process.argv[3] || '40,60');
const src = `
loadstring = loadstring or load
math.atan2 = math.atan2 or math.atan
unpack = unpack or table.unpack
local function stub()
  return setmetatable({}, { __index = function(t, k) return function() return stub() end end })
end
local scripts, textures, lines = {}, {}, {}
local function obj(kind)
  local o = { shown = false, kind = kind }
  o.Show = function(self) self.shown = true end
  o.Hide = function(self) self.shown = false end
  o.IsShown = function(self) return self.shown end
  o.IsVisible = function(self) return self.shown end
  o.SetVertexColor = function(self, r, g, b, a) self.color = { r, g, b, a } end
  o.SetColorTexture = function(self, r, g, b, a) self.color = { r, g, b, a } end
  o.SetSize = function(self, w, h) self.size = w end
  o.SetScript = function(self, what, fn) scripts[#scripts + 1] = { what = what, fn = fn, frame = self } end
  o.GetFrameLevel = function() return 1 end
  o.GetScale = function() return 1 end
  o.GetSize = function() return 1000, 667 end
  o.GetWidth = function() return 140 end
  o.GetZoom = function() return 0 end
  o.GetChildren = function() return end
  o.CreateTexture = function() local t = obj("tex") textures[#textures + 1] = t return t end
  o.CreateLine = function() local l = obj("line") lines[#lines + 1] = l return l end
  o.CreateFontString = function() local f = obj("font") f.SetText = function(self, t) self.text = t end f.GetText = function(self) return self.text end f.GetStringHeight = function() return 12 end f.GetStringWidth = function() return 50 end return f end
  return setmetatable(o, { __index = function(t, k) if type(k) == "string" and k:match("^%u") then return function() return stub() end end end })
end
function CreateFrame() return obj("frame") end
UIParent = obj("frame")
Minimap = obj("frame")
WorldMapFrame = obj("frame")
local canvas = obj("frame")
WorldMapFrame.GetCanvas = function() return canvas end
local ZID = tonumber(ZONE)
WorldMapFrame.GetMapID = function() return ZID end
C_Timer = { After = function() end, NewTicker = function() end }
SlashCmdList = {}
local clock = 100
function GetTime() clock = clock + 1 return clock end
function IsInInstance() return false end
function date() return "" end
function GetCVar() return "0" end
function GetPlayerFacing() return 0 end
function UnitOnTaxi() return false end
function UnitLevel() return 60 end
function UnitRace() return "Dwarf", "Dwarf" end
function UnitClass() return "WARRIOR", "WARRIOR" end
function UnitFactionGroup() return "Alliance" end
function UnitName() return "T" end
function GetRealmName() return "R" end
function UnitXP() return 0 end
function UnitXPMax() return 1 end
STANDARD_TEXT_FONT = "x"
C_Map = { GetBestMapForUnit = function() return ZID end, GetAreaInfo = function(id) return "Area" .. id end,
  GetPlayerMapPosition = function() return nil end, GetMapInfo = function() return nil end, GetMapRectOnMap = function() return nil end }
C_QuestLog = { GetLogIndexForQuestID = function() return nil end, IsQuestFlaggedCompleted = function() return false end,
  GetNumQuestLogEntries = function() return 0, 0 end, GetInfo = function() return nil end }
function GetRealZoneText() return "Area" .. ZID end
local WF = {}
for i = 0, 4 do assert(loadstring(_G["SRC" .. i], "f" .. i))("Wayfarer", WF) end
WF.safe = function(fn) return fn end
WayfarerDB = { chars = {}, idFix = {}, log = {}, skipGrey = true, mapLine = true }
WF.db = WayfarerDB
WF.manual = {}
WF.char = { manual = WF.manual }
function WF:BuildLooseEnds() return {} end
function WF:ZoneID(name) return name and tonumber((name:gsub("Area", ""))) end
local SX = ({ [616] = 34.31, [618] = 71, [139] = 40.3125 })[ZID]
local SY = ({ [616] = 24.765, [618] = 47.3333, [139] = 26.875 })[ZID]
local px, py = POS:match("([%d.]+),([%d.]+)")
local PN, PW = tonumber(px) * SX, tonumber(py) * SY
function WF:ToWorld(map, x, y) return 1, x * 100 * SX, y * 100 * SY end
function WF:PlayerWorld() return 1, PN, PW end
function WF:PlayerWorldFor() return 1, PN, PW end
C_Map.GetPlayerMapPosition = function() return { GetXY = function() return PN / SX / 100, PW / SY / 100 end } end
function WF:PlayerZonePos() return "Area" .. ZID, PN / SX, PW / SY end
local said = {}
function WF:Print(m) said[#said + 1] = m end
WF:Reevaluate(true)
local name = ({ [616] = "hyjal", [618] = "winterspring", [139] = "epl" })[ZID]
SlashCmdList.WAYFARER("farm " .. name)
local g = WF.guide
io.write("on: " .. tostring(g and g.key) .. " step " .. tostring(WF.step and WF.step.t) .. "\\n")
local r = WF:Route()
io.write("route: " .. tostring(r and #r) .. " " .. tostring(r and r[1] and r[1].loop) .. " zone " .. tostring(WF.step.zone) .. " data " .. tostring(WF:LoopData(g) and #WF:LoopData(g)) .. "\\n")
WF:BuildUI()
WF:BuildMapLine()
WF.Nav:BuildMinimap()
local function run(what)
  for _, s in ipairs(scripts) do if s.what == "OnUpdate" then s.fn(s.frame, 1) end end
end
run() run()
local st = WF.mapStats
local gold, blue = 0, 0
for _, l in ipairs(lines) do
  if l.shown and l.color then
    if l.color[3] > 0.9 then blue = blue + 1 elseif l.color[1] == 1 then gold = gold + 1 end
  end
end
io.write(string.format("world map: loop of %d corners drawn as %d lines (%d gold ahead, %d blue), %d numbered markers\\n",
  st.loop or -1, st.lines or -1, gold, blue, (st.markers or 0)))
local dg, db = 0, 0
for _, t in ipairs(textures) do
  if t.shown and t.size and t.size <= 5 and t.color then
    if t.color[3] > 0.9 then db = db + 1 elseif t.color[1] == 1 then dg = dg + 1 end
  end
end
io.write(string.format("minimap: %d gold dots ahead, %d blue dots; draw is the loop: %s\\n", dg, db, tostring(WF.draw and WF.draw.loop)))
local distText
for _, t in ipairs(textures) do end
local f = WF.frame
io.write("arrow text: " .. tostring(f and f.dist and f.dist.text) .. "\\n")
io.write("window title: " .. tostring(f and f.title and f.title.text) .. "\\n")
`;
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
