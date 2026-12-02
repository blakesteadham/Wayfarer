// Checks the live "empty the place you are in first" rule with a mock Un'Goro.
const {lua, lauxlib, lualib, to_luastring} = require('fengari'); const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const W = '/home/claude/Wayfarer/';
['Core.lua', 'Data/Quests.lua', 'Guides/Gen_Alliance.lua', 'Guides/Tuning.lua'].forEach((f, i) => { lua.lua_pushstring(L, to_luastring(fs.readFileSync(W + f, 'utf8'))); lua.lua_setglobal(L, to_luastring('SRC' + i)); });
const src = `
unpack = unpack or table.unpack; loadstring = loadstring or load
local dummy = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return dummy end ; SlashCmdList = {} ; function GetTime() return 0 end
function IsInInstance() return false end ; function UnitLevel() return 53 end ; function UnitFactionGroup() return "Alliance" end
function UnitRace() return "Dwarf", "Dwarf" end ; function UnitClass() return "Warrior", "WARRIOR" end
function CreateVector2D(x, y) return { GetXY = function() return x, y end } end
C_Timer = { After = function() end }
local here = { x = 0.44, y = 0.08 }
C_Map = setmetatable({ GetAreaInfo = function(id) return "Area" .. id end, GetBestMapForUnit = function() return 490 end,
  GetPlayerMapPosition = function() return CreateVector2D(here.x, here.y) end, GetMapInfo = function() return { parentMapID = 0 } end },
  { __index = function() return function() end end })
local log, done = {}, {}
C_QuestLog = setmetatable({ IsQuestFlaggedCompleted = function(q) return done[q] or false end, GetLogIndexForQuestID = function(q) return log[q] and 1 or nil end,
  IsOnQuest = function(q) return log[q] ~= nil end, IsComplete = function(q) return log[q] == "done" end, ReadyForTurnIn = function(q) return log[q] == "done" end,
  GetQuestObjectives = function() return {} end }, { __index = function() return function() end end })
local WF = {}
for i = 0, 3 do local c = assert(loadstring(_G["SRC" .. i])) ; c("Wayfarer", WF) end
WF.db = {} ; WF.manual = {} ; WF.char = {} ; WF.idFix = {} ; WF.class = "WARRIOR"
function WF:ZoneID(name) return name and tonumber((name:gsub("Area", ""))) end
function WF:ToWorld(map, x, y) return 1, x * 3700, y * 2500 end          -- one zone, about 3700 yd wide
local g ; for _, x in ipairs(WF.guides) do if x.key == "G-A-490-51" then g = x end end
for i, st in ipairs(g.steps) do st.exact = st.q ~= nil ; if st.az then st.zone = "Area" .. st.az end end
local function first() for i = 1, #g.steps do if not WF:IsDone(g, i) then return i end end end
local function show(label)
  local i0 = first()
  local ok, j = pcall(WF.NearbyFirst, WF, g, i0)
  if not ok then print(label, "ERROR", j) return end
  print(label .. "\\n    next in the plan: " .. i0 .. " " .. g.steps[i0].text:sub(1, 44) .. "\\n    shown instead:    " .. (j and (j .. " " .. g.steps[j].text:sub(1, 44)) or "(nothing: the planned step stands)"))
end
show("standing at Marshal's Refuge, nothing taken yet")
here = { x = 0.63, y = 0.69 } show("standing at the raft in the south-east")
here = { x = 0.44, y = 0.08 } log[4503] = "done" log[3844] = nil done[3844] = true done[3845] = true
show("at Marshal's Refuge with Shizzle's Flyer finished")
here = { x = 0.25, y = 0.41 } show("out west among the pterrordax (nothing to pick up nearby)")
`;
if (lauxlib.luaL_dostring(L, to_luastring(src))) console.log('ERR', lua.lua_tojsstring(L, -1));
