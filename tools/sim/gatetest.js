const {lua, lauxlib, lualib, to_luastring} = require('fengari'); const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const W = '/home/claude/Wayfarer/';
['Core.lua', 'Data/Quests.lua', 'Guides/Gen_Alliance.lua', 'Guides/Gen_Horde.lua', 'Guides/Tuning.lua'].forEach((f, i) => { lua.lua_pushstring(L, to_luastring(fs.readFileSync(W + f, 'utf8'))); lua.lua_setglobal(L, to_luastring('SRC' + i)); });
const src = `
unpack = unpack or table.unpack; loadstring = loadstring or load
local dummy = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return dummy end ; SlashCmdList = {} ; local T = 0 ; function GetTime() return T end
function IsInInstance() return false end ; function UnitLevel() return 17 end ; function UnitFactionGroup() return "Alliance" end
C_Timer = { After = function() end } ; C_Map = setmetatable({}, { __index = function() return function() end end })
local log = {}
C_QuestLog = setmetatable({ IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function(q) return log[q] and 1 or nil end,
  IsOnQuest = function(q) return log[q] or false end }, { __index = function() return function() end end })
local WF = {}
for i = 0, 4 do local c = assert(loadstring(_G["SRC" .. i])) ; c("Wayfarer", WF) end
WF.db = {} ; WF.manual = {} ; WF.char = {} ; WF.idFix = {}
local g ; for _, x in ipairs(WF.guides) do if x.key == "G-A-D-TheDeadmines" then g = x end end
for i, st in ipairs(g.steps) do st.exact = st.q ~= nil if st.gate then g.gate = i end if st.run then g.runStep = i end end
local function first()
  for i, st in ipairs(g.steps) do local ok, done = pcall(WF.IsDone, WF, g, i) if not ok then return "ERROR " .. tostring(done) end if not done then return i .. ": " .. st.text:sub(1, 70) end end
  return "all done"
end
local sub = "Moonbrook" ; function GetSubZoneText() return sub end ; function GetRealZoneText() return "Westfall" end
print("in Moonbrook, nothing chosen   ->", first())
sub = "The Deadmines" ; T = 5
print("in the Deadmines cave          ->", first())
log[168] = true ; T = 10
print("same, carrying Collecting Memories ->", first())
-- reputation
local rep = 3
C_Reputation = { GetFactionDataByID = function(id) return { reaction = rep } end }
print("Report to Rageroar held at Unfriendly:", WF:RepHeld(86752) ~= nil, "| unrelated quest held:", WF:RepHeld(167) ~= nil)
rep = 4 ; T = 20
print("Report to Rageroar held at Neutral:  ", WF:RepHeld(86752) ~= nil)
C_Reputation = { GetFactionDataByID = function(id) return nil end } ; T = 30
print("held when the faction is not in your list yet:", WF:RepHeld(86752) ~= nil)
`;
if (lauxlib.luaL_dostring(L, to_luastring(src))) console.log('ERR', lua.lua_tojsstring(L, -1));
