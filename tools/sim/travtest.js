// Checks the "fly there first" logic with a small made-up world.
const {lua, lauxlib, lualib, to_luastring} = require('fengari'); const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const W = '/home/claude/Wayfarer/';
const set = (k, v) => { lua.lua_pushstring(L, to_luastring(v)); lua.lua_setglobal(L, to_luastring(k)); };
['Core.lua', 'Data/Quests.lua', 'Guides/Gen_Alliance.lua'].forEach((f, i) => set('SRC' + i, fs.readFileSync(W + f, 'utf8')));
const src = `
unpack = unpack or table.unpack; loadstring = loadstring or load
local dummy = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return dummy end
SlashCmdList = {} ; function GetTime() return 0 end ; function IsInInstance() return false end ; function date() return "" end
C_Timer = { After = function() end }
function UnitFactionGroup() return "Alliance" end
function CreateVector2D(x, y) return { GetXY = function() return x, y end } end
-- zones are maps laid out on one continent (0) or another (1); a city map answers with continent 99
local ORIGIN = { [1537] = { 0, 5000, 5000 }, [51] = { 0, 2000, 5200 }, [1] = { 0, 5200, 5600 }, [440] = { 1, -8000, 3000 }, [1519] = { 0, -3000, 4000 },
  [148] = { 1, 6000, 1000 }, [11] = { 0, 7000, 5500 }, [15] = { 1, -3000, 2500 }, [17] = { 1, -1000, 2000 }, [33] = { 0, -9000, 4500 }, [16591] = { 0, -6000, 6500 }, [267] = { 0, 9000, 5000 }, [14] = { 1, 1000, 500 }, [85] = { 0, 12000, 4500 } }
local here = { map = 1537, x = 0.2, y = 0.6 }
C_Map = { GetAreaInfo = function(id) return "Area" .. id end, GetBestMapForUnit = function() return here.map end,
  GetPlayerMapPosition = function(m) if m == here.map then return CreateVector2D(here.x, here.y) end if m == 9000 then return CreateVector2D(0.5, 0.5) end end,
  GetMapInfo = function(m) return { parentMapID = (m ~= 9000) and 9000 or 0, mapType = 3 } end }
C_QuestLog = setmetatable({}, { __index = function() return function() return nil end end })
function print() end
local WF = {}
for i = 0, 2 do local c = assert(loadstring(_G["SRC" .. i])) ; c("Wayfarer", WF) end
WF.db = { }; WF.manual = {}; WF.char = { taxi = {} }
function WF:ZoneID(name) return name and tonumber((name:gsub("Area", ""))) end
local CITY = false
function WF:ToWorld(map, x, y)
  if map == 9000 then return 0, 5000 + 0.2 * 1000, 5000 + 0.6 * 1000 end   -- parent map knows the true spot
  local o = ORIGIN[map] ; if not o then return nil end
  if CITY and map == 1537 then return 99, x, y end
  return o[1], o[2] + x * 1000, o[3] + y * 1000
end
local function known(az) for _, m in ipairs(WF:Masters()) do if m.az == az then WF.char.taxi[#WF.char.taxi + 1] = { m.c, m.n, m.w } end end end
local function try(label)
  local gc, gn, gw = WF:ToWorld(51, 0.6599, 0.6217)
  local pc, pn, pw = WF:PlayerWorldFor(gc)
  local s, l = WF:Travel(gc, gn, gw, pc, pn, pw)
  io.write(label, ": you on continent ", tostring(pc), " -> ", s and (s.name .. " (" .. s.zone .. ") to " .. l.name .. " (" .. l.zone .. ")") or "walk straight there", "\\n")
end
try("no flight paths known")
known(1537) try("only Ironforge known")
known(51) try("Ironforge + Searing Gorge known")
CITY = true try("same, city map answers oddly")
CITY = false here = { map = 51, x = 0.40, y = 0.32 } try("standing in Searing Gorge")
local function cross(label, from, to)
  here = { map = from, x = 0.5, y = 0.5 }
  local gc, gn, gw = WF:ToWorld(to, 0.5, 0.5)
  local pc, pn, pw = WF:PlayerWorld()
  local a, b, kind = WF:Crossing(pc, pn, pw, gc, gn, gw)
  io.write(label, ": ", a and (kind .. " from " .. a[4] .. " to " .. b[4]) or "no crossing found", "\\n")
end
cross("Ironforge -> Tanaris", 1537, 440)
cross("Ironforge -> Darkshore", 1537, 148)
cross("Tanaris -> Searing Gorge", 440, 51)
cross("Darkshore -> Wetlands", 148, 11)
cross("Stranglethorn -> Barrens", 33, 17)
WF.guide = { title = "T" } ; function WF:Shown() return { text = "step", zone = "Area51" } end ; function WF:Route() return { { 51, 0.5, 0.5 } } end
WF:Snapshot("12 yd") WF:Snapshot("13 yd") io.write(#WF.db.live, " ", WF.db.live[1], "\\n")
-- a city with no player map: raw position first, then the zone name
function UnitFactionGroup() return "Alliance" end
WF.Shown, WF.Route = nil, nil
local realBest = C_Map.GetBestMapForUnit
C_Map.GetBestMapForUnit = function() return nil end
function UnitPosition() return 5200, 5600, 0, 0 end
local c, n, w = WF:PlayerWorld() io.write("no map, raw position: ", tostring(c), " ", tostring(n), " ", tostring(w), " approx ", tostring(WF.posApprox), "\\n")
UnitPosition = nil
function GetRealZoneText() return "Area1537" end
c, n, w = WF:PlayerWorld() io.write("no map, no raw position: ", tostring(c), " ", tostring(n), " ", tostring(w), " approx ", tostring(WF.posApprox), "\\n")
do local gc, gn, gw = WF:ToWorld(51, 0.66, 0.62) local s, l = WF:Travel(gc, gn, gw, c, n, w) io.write("  travel from there: ", s and (s.name .. " to " .. l.name) or "none", "\\n") end
C_Map.GetBestMapForUnit = realBest
function UnitFactionGroup() return "Horde" end
cross("Horde, Durotar -> Tirisfal", 14, 85)
cross("Horde, Stranglethorn -> Durotar", 33, 14)
`;
if (lauxlib.luaL_dostring(L, to_luastring(src))) console.log('ERR', lua.lua_tojsstring(L, -1));
