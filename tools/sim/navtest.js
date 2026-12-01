const fengari = require('fengari');
const {lua, lauxlib, lualib, to_luastring} = fengari;
const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const src = `
local tick
local now = 0
function GetTime() return now end
C_Timer = { NewTicker = function(_, fn) tick = fn end, After = function() end }
function UnitOnTaxi() return false end
function IsFlying() return false end
unpack = unpack or table.unpack
local WF = { db = { record = true } }
WF.try = function(fn, ...) if type(fn) ~= "function" then return nil end local r = { pcall(fn, ...) } if r[1] then return unpack(r, 2) end end
WF.safe = function(fn) return function(...) local ok, e = pcall(fn, ...) if not ok then error(e) end end end
local pos = { 1, 0, 0 }
function WF:PlayerWorld() return pos[1], pos[2], pos[3] end
function WF:ToWorld(m, x, y) return 1, x, y end
local chunk = assert(loadstring or load)(NAVSRC, "Nav.lua")
chunk("Wayfarer", WF)
local Nav = WF.Nav
local function walk(n1, w1, n2, w2)
  local d = math.sqrt((n2-n1)^2 + (w2-w1)^2)
  for i = 0, math.floor(d / 3) do
    local f = math.min(1, i * 3 / d)
    pos = { 1, n1 + (n2-n1)*f, w1 + (w2-w1)*f }
    tick()
  end
end
local function show(label, pts, why)
  if not pts then print(label, "STRAIGHT:", why) return end
  local c = {}
  for i, p in ipairs(pts) do if p.corner then c[#c+1] = math.floor(p[1]) .. "," .. math.floor(p[2]) end end
  print(label, "PATH len " .. math.floor(pts[1].left) .. " corners " .. table.concat(c, " > "))
end
-- 1. L-shaped walk around a wall: north 300, west 300
walk(0, 0, 300, 0); walk(300, 0, 300, 300)
show("1 around the wall (straight 420)", Nav:Find(1, 2, 1, 298, 297))
-- 2. goal 60 yd past the end of known ground
show("2 partial then straight", Nav:Find(1, 2, 1, 300, 360))
-- 3. fresh ground: walk from the start east 100 yd, target 80 yd further on unknown ground
walk(0, 0, 0, -100)
show("3 fresh ground toward target", Nav:Find(1, 0, -100, 10, -180))
-- 4. target back where you came from: known trail should be used
show("4 back along own trail", Nav:Find(1, 0, -100, 250, 0))
-- 5. short hop on open ground next to a long recorded loop
walk(0, -100, 200, -100); walk(200, -100, 200, -160); walk(200, -160, 0, -160)
show("5 loop vs 60 yd straight", Nav:Find(1, 0, -100, 0, -160))
-- 6. cached path progress with a shortcut
local path = Nav:Path(1, 2, 1, 298, 297)
print("6 path", #path, "i", path.i)
path = Nav:Path(1, 300, 40, 298, 297)   -- jumped far ahead, standing on the path
print("6 after shortcut i", path.i, "remaining", math.floor(Nav:Remaining(path, 300, 40)))
print("far", Nav:Find(1, 2, 1, -900, -900))
local s = Nav:Straight({ {0, 50, 0, via = {}}, {0, 50, 80} }, 1, 0, 0)
print("straight", #s, s[#s][1], s[#s][2], s[#s].corner)
`;
const navsrc = fs.readFileSync('/home/claude/Wayfarer/Nav.lua','utf8').split('---------------------------------------------------------------------------\n-- Minimap trail')[0];
lua.lua_pushstring(L, to_luastring(navsrc)); lua.lua_setglobal(L, to_luastring("NAVSRC"));
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
