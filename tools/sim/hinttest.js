// What the window says under a step, for the two cases that tripped Blake up.
const {lua, lauxlib, lualib, to_luastring} = require('fengari'); const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const W = '/home/claude/Wayfarer/';
['Core.lua', 'Data/Quests.lua', 'Guides/Gen_Alliance.lua'].forEach((f, i) => { lua.lua_pushstring(L, to_luastring(fs.readFileSync(W + f, 'utf8'))); lua.lua_setglobal(L, to_luastring('SRC' + i)); });
const src = `
unpack = unpack or table.unpack; loadstring = loadstring or load
local dummy = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return dummy end ; SlashCmdList = {} ; function GetTime() return 0 end
C_Timer = { After = function() end } ; C_Map = setmetatable({}, { __index = function() return function() end end })
local log, bags, objs = {}, {}, {}
C_QuestLog = setmetatable({ IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function(q) return log[q] and 1 or nil end,
  IsOnQuest = function(q) return log[q] ~= nil end, IsComplete = function(q) return log[q] == "done" end, ReadyForTurnIn = function(q) return log[q] == "done" end,
  GetQuestObjectives = function(q) return objs[q] or {} end }, { __index = function() return function() end end })
C_Item = { GetItemCount = function(id) return bags[id] or 0 end }
local WF = {}
for i = 0, 2 do local c = assert(loadstring(_G["SRC" .. i])) ; c("Wayfarer", WF) end
WF.db = {} ; WF.manual = {} ; WF.char = {} ; WF.idFix = {}
local function show(label, st)
  st.exact = true
  local lines = WF:StepHints(st)
  print(label) ; for _, l in ipairs(lines) do print("    " .. l) end ; if #lines == 0 then print("    (no extra lines)") end
end
log[4142] = "open"
show("A Visit to Gregan, no Bloodpetal in bags", { t = "turnin", q = 4142 })
bags[11316] = 1
show("A Visit to Gregan, Bloodpetal in bags", { t = "turnin", q = 4142 })
log[3883] = "open" ; bags[11132] = 1 ; objs[3883] = { { text = "Hive Wall Sample: 0/1", finished = false, numFulfilled = 0 } }
show("Alien Ecology, vial in bags", { t = "do", q = 3883 })
bags[11132] = 0 ; objs[3883] = { { text = "Hive Wall Sample: 1/1", finished = true, numFulfilled = 1 } } ; log[3883] = "done"
show("Alien Ecology, vial used and sample collected (hand-in)", { t = "turnin", q = 3883 })
show("a quest not yet taken", { t = "accept", q = 4503 })
`;
if (lauxlib.luaL_dostring(L, to_luastring(src))) console.log('ERR', lua.lua_tojsstring(L, -1));
