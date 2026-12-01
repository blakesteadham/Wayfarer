const fengari = require('fengari');
const {lua, lauxlib, lualib, to_luastring} = fengari;
const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const src = `
function GetTime() return 0 end
C_Timer = { NewTicker = function() end }
unpack = unpack or table.unpack
local WF = { db = {} }
WF.try = function(fn, ...) if type(fn) == "function" then return fn(...) end end
WF.safe = function(fn) return fn end
local chunk = assert((loadstring or load)(NAVSRC, "Nav.lua"))
chunk("Wayfarer", WF)
local Nav = WF.Nav
local function W(x, y) return -3877.08 - y * 32.8333, 1802.08 - x * 49.25 end
local function world(nodes) local w = {} for i, nd in ipairs(nodes) do local n, ww = W(nd[1], nd[2]); w[i] = { n, ww } end return w end
local anvil = { nodes = { { 28.82, 69.90, r = 10 }, { 28.78, 68.84, r = 8 }, { 28.52, 67.60, r = 8 }, { 28.81, 66.81, r = 8 }, { 29.06, 66.55, r = 8 } }, boxes = { { 28.15, 65.7, 29.45, 68.6 }, { 28.55, 68.6, 29.05, 69.85 } },
  enter = "ENTER", follow = "FOLLOW", leave = "LEAVE", out = "OUT" }
local cave = { nodes = { { 26.86, 80.05, r = 12 }, { 27.25, 80.91 }, { 29.07, 78.82 }, { 30.18, 79.27 }, { 30.40, 80.18 } },
  enter = "ENTER", follow = "FOLLOW", leave = "LEAVE", out = "OUT" }
local function inBox(bs, x, y) if not bs then return false end for _, b in ipairs(bs) do if x >= b[1] and x <= b[3] and y >= b[2] and y <= b[4] then return true end end return false end
local function run(label, ch, x, y, toInside, at)
  local w = world(ch.nodes)
  local pn, pw = W(x, y)
  local st = Nav:ChainSteps(ch, w, pn, pw, toInside, at, inBox(ch.boxes, x, y))
  local t = {}
  for _, s in ipairs(st) do t[#t + 1] = s[1] .. ":" .. tostring(s[2]) end
  print(label .. " -> " .. (#t > 0 and table.concat(t, ", ") or "(straight)"))
end
run("a Sten outside -> Felix (at 3)     ", anvil, 29.93, 71.20, true, 3)
run("a2 from Grelin side -> Teo (at 5)  ", anvil, 27.80, 71.40, true, 5)
run("b just inside door -> Teo (at 5)   ", anvil, 28.80, 69.70, true, 5)
run("c at Felix -> outside target       ", anvil, 28.56, 67.69, false)
run("c2 at Teo -> outside target        ", anvil, 28.83, 66.19, false)
run("d at Durnan -> Felix (at 3)        ", anvil, 28.79, 66.43, true, 3)
run("d2 at Felix -> Teo (at 5)          ", anvil, 28.56, 67.69, true, 5)
run("d3 at Grund -> Felix (at 3)        ", anvil, 28.65, 67.49, true, 3)
run("e outside -> outside target        ", anvil, 29.93, 71.20, false)
run("e2 outside by door -> outside      ", anvil, 28.85, 70.15, false)
run("e3 outside, 15 yd west of door     ", anvil, 28.50, 69.60, false)
run("e4 outside heading to mountain path", anvil, 27.90, 69.40, false)
run("e5 outside at path start           ", anvil, 25.00, 69.00, false)
run("e6 outside east of door -> outside ", anvil, 29.30, 69.70, false)
run("f bucket outside -> Grik'nir       ", cave, 26.30, 79.30, true)
run("g mid cave -> Grik'nir             ", cave, 29.00, 79.00, true)
run("h at Grik'nir -> outside target    ", cave, 30.50, 80.20, false)
run("i at cave mouth -> Grik'nir        ", cave, 26.93, 80.03, true)
run("j outside near mouth -> outside    ", cave, 26.60, 79.70, false)
run("j2 hillside 15 yd beside 1st leg   ", cave, 26.80, 80.50, false)
run("j3 inside on 1st leg -> outside    ", cave, 27.10, 80.55, false)
run("k Grelin camp -> outside target    ", cave, 25.08, 75.71, false)
`;
const navsrc = fs.readFileSync('/home/claude/Wayfarer/Nav.lua','utf8').split('---------------------------------------------------------------------------\n-- Minimap trail')[0];
lua.lua_pushstring(L, to_luastring(navsrc)); lua.lua_setglobal(L, to_luastring("NAVSRC"));
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
