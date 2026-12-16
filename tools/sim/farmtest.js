// Plays a mock character through the chapters the way the addon would lead
// them, to catch errors, dead ends and gaps. node playtest.js Race CLASS Faction [startLevel]
const fengari = require('fengari');
const {lua, lauxlib, lualib, to_luastring} = fengari;
const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const [race, cls, faction, startLevel, verbose] = process.argv.slice(2);
const W = '/home/claude/Wayfarer/';
const files = ['Core.lua', 'Data/Quests.lua'].concat((process.env.GUIDES || 'Guides/Gen_Alliance.lua,Guides/Gen_Horde.lua').split(','));
const set = (k, v) => { lua.lua_pushstring(L, to_luastring(v)); lua.lua_setglobal(L, to_luastring(k)); };
files.forEach((f, i) => set('SRC' + i, fs.readFileSync(W + f, 'utf8')));
set('FILES', files.join(','));
set('P_RACE', race); set('P_CLASS', cls); set('P_FACTION', faction); set('P_LEVEL', startLevel || '1'); set('RUN', process.env.RUN || ''); set('LEFT', process.env.LEFT || ''); set('PIN', process.env.PIN || ''); set('NAME', process.env.NAME || ''); set('VERBOSE', verbose || '');
set('SUB', process.env.HERE || ''); set('ZONES', process.env.ZONES || ''); set('ACCEPT', process.env.ACCEPT || ''); set('LOGCAP', process.env.LOGCAP || '25'); set('OBJS', process.env.OBJS || ''); set('GROUP', process.env.GROUP || ''); set('SEE', process.env.SEE || ''); set('RISE', process.env.RISE || ''); set('POS', process.env.POS || ''); set('REP', process.env.REP || ''); set('DUMPKEY', process.env.DUMPKEY || ''); set('DUMPFROM', process.env.DUMPFROM || '1'); set('DUMPTO', process.env.DUMPTO || '9999'); set('HINTS', process.env.HINTS || ''); set('TAGELITE', process.env.TAGELITE || ''); set('NOADOPT', process.env.NOADOPT || ''); set('UNPIN', process.env.UNPIN || ''); set('READYQ', process.env.READYQ || ''); set('MANUAL', process.env.MANUAL || ''); set('DONEQ', process.env.DONEQ || ''); set('LOGQ', process.env.LOGQ || ''); set('VARIANT', process.env.VARIANT || 'classic'); set('ROUTECHECK', process.env.ROUTECHECK || '');
const src = `
unpack = unpack or table.unpack
loadstring = loadstring or load
local level, frac = tonumber(P_LEVEL), 0
local log, completed = {}, {}
local dummy = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return dummy end
SlashCmdList = {}
function GetTime() return 0 end
function IsInInstance() return false end
function date() return "" end
C_Timer = { After = function() end, NewTicker = function() end }
function UnitLevel() return level end
function UnitRace() return P_RACE, P_RACE end
function UnitClass() return P_CLASS, P_CLASS end
function UnitFactionGroup() return P_FACTION end
function UnitName() return NAME ~= "" and NAME or "Tester" end
function GetRealmName() return "Test" end
function UnitXP() return 0 end
function UnitXPMax() return 1 end
function GetQuestGreenRange() return level < 10 and 5 or (level < 20 and 6 or (level < 40 and 8 or 10)) end
function CreateVector2D(x, y) return { GetXY = function() return x, y end } end
C_Map = { GetAreaInfo = function(id) return "Area" .. id end, GetBestMapForUnit = function() return 1 end,
  GetPlayerMapPosition = function() return nil end, GetMapInfo = function() return nil end }
C_QuestLog = {
  GetLogIndexForQuestID = function(id) return log[id] and 1 or nil end,
  IsQuestFlaggedCompleted = function(id) return completed[id] or false end,
  IsComplete = function(id) return log[id] == "done" end,
  ReadyForTurnIn = function(id) return log[id] == "done" end,
  GetQuestObjectives = function(id) if OBJS ~= "" and log[id] then return { { text = "objective", finished = log[id] == "done" } } end return nil end,
  GetNumQuestLogEntries = function() local c = 0 for _ in pairs(log) do c = c + 1 end return c, c end,
  GetMaxNumQuestsCanAccept = function() return tonumber(LOGCAP) or 25 end,
  GetInfo = function() return nil end,
}
local prints = {}
function print(...) end
local WF = {}
local i = 0
for f in FILES:gmatch("[^,]+") do
  local chunk, err = loadstring(_G["SRC" .. i], f)
  if not chunk then io.write("LOAD ERROR " .. f .. ": " .. tostring(err) .. "\\n") os.exit(1) end
  chunk("Wayfarer", WF)
  i = i + 1
end
WF.safe = function(fn) return fn end
WayfarerDB = { chars = {}, idFix = {}, log = {}, skipGrey = true, looseEnds = false }
WF.db = WayfarerDB
if GROUP ~= "" then WayfarerDB.groupQuests = true end
if REP ~= "" then
  local rep = {}
  for f, r in REP:gmatch("(%d+):(%d+)") do rep[tonumber(f)] = tonumber(r) end
  C_Reputation = { GetFactionDataByID = function(f) return rep[f] and { reaction = rep[f] } or nil end }
end
if TAGELITE ~= "" then
  local tags = {}
  for q in TAGELITE:gmatch("%d+") do tags[tonumber(q)] = true end
  C_QuestLog.GetQuestTagInfo = function(id) return { tagID = tags[id] and 1 or 0, tagName = tags[id] and "Elite" or nil } end
end
WF.manual = {}
WF.char = { manual = WF.manual, pin = PIN ~= '' and PIN or nil }
function WF:BuildLooseEnds() return {} end
function WF:ZoneID(name) return name and tonumber((name:gsub("Area", ""))) end
function WF:ToWorld(map, x, y) return map, x * 1000, y * 1000 end
if POS ~= "" then
  -- stand at a map position (percent) in the zone given by ZONES; the zone is sized like Mount Hyjal
  local px, py = POS:match("([%d.]+),([%d.]+)")
  px, py = tonumber(px), tonumber(py)
  local zmap = tonumber(ZONES:match("%d+"))
  function WF:ToWorld(map, x, y) return map, x * 3450, y * 2300 end
  function WF:PlayerWorldFor(c) return zmap, px / 100 * 3450, py / 100 * 2300 end
end
function WF:PlayerZonePos() return nil end
function WF:Print() end
local Q = WF.Q
local function bit(mask, b) return mask % (b * 2) >= b end
local RB = { Human = 1, Orc = 2, Dwarf = 4, NightElf = 8, Scourge = 16, Tauren = 32, Gnome = 64, Troll = 128 }
local CB = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
-- What the game itself would allow.
local function offered(id)
  local d = Q[id]
  if not d then return true end
  if d[3] > level then return false, "level" end
  local rb = RB[P_RACE] or (P_FACTION == "Horde" and 2 ^ 33 or 2 ^ 32)
  if d[4] > 0 and not bit(d[4], rb) then return false, "race" end
  if d[5] > 0 and not bit(d[5], CB[P_CLASS]) then return false, "class" end
  return true
end
local out = io.write
local function replan()
  WF:Reevaluate(true)
end

local said = {}
function WF:Print(m) said[#said + 1] = tostring(m) end
local PX, PY, PZ = 50, 50, tonumber(ZONES:match("%d+") or "616")
function WF:PlayerWorld() return PZ, PX * 10, PY * 10 end
function WF:ToWorld(map, x, y) return map, x * 1000, y * 1000 end
function GetRealZoneText() return "Area" .. PZ end
replan()
local function has(prefix) for _, g in ipairs(WF.chapters) do if g.key:match(prefix) then return true end end return false end
out("level " .. level .. ": farm loop in route without choosing: " .. tostring(has("^FARM")) .. "; step: " .. tostring(WF.step and WF.step.text) .. "\\n")
local slash = SlashCmdList.WAYFARER
said = {} ; slash("farm") ; out("/wf farm -> " .. tostring(said[1]) .. "\\n")
-- stand at POS and choose the loop
if POS ~= "" then local a, b = POS:match("([%d.]+),([%d.]+)") PX, PY = tonumber(a), tonumber(b) end
if os.getenv("FAR") then
  local keep = PZ ; PZ = 1537
  said = {} ; slash("farm " .. PIN)
  out("chosen in Ironforge -> step " .. tostring(WF.stepIndex) .. " " .. tostring(WF.step and WF.step.text) .. "\\n")
  PZ = keep ; WF:Refresh()
  out("arrived in the zone at " .. PX .. "," .. PY .. " -> step " .. tostring(WF.stepIndex) .. " " .. tostring(WF.step and WF.step.text) .. "\\n")
else
said = {} ; slash("farm " .. (PIN ~= "" and PIN or "hyjal"))
end
local g = WF.guide
out("/wf farm " .. PIN .. " -> [" .. tostring(g and g.key) .. "] step " .. tostring(WF.stepIndex) .. "/" .. tostring(g and #g.steps) .. " " .. tostring(WF.step and WF.step.text) .. " at " .. tostring(WF.step and WF.step.x) .. "," .. tostring(WF.step and WF.step.y) .. "\\n")
out("  chat: " .. tostring(said[#said]) .. "\\n")
-- nearest waypoint check
local best, bd
for i, st in ipairs(g.steps) do local d = (st.x - PX) ^ 2 + (st.y - PY) ^ 2 if not bd or d < bd then best, bd = i, d end end
out("  nearest waypoint is " .. best .. (best == WF.stepIndex and " (OK)" or " (WRONG)") .. "\\n")
-- walk two full laps, arriving at each waypoint
local start, seen, laps, n = WF.stepIndex, {}, 0, 0
while n < #g.steps * 2 + 5 do
  n = n + 1
  local s = WF.step
  if not s or WF.guide ~= g then out("LEFT THE LOOP after " .. n .. " waypoints: " .. tostring(WF.guide and WF.guide.key) .. "\\n") break end
  PX, PY = s.x, s.y
  local i0 = WF.stepIndex
  WF:Near(5)
  WF:Refresh()
  if WF.stepIndex and WF.stepIndex < i0 then laps = laps + 1 end
end
out("  walked " .. n .. " waypoints, wrapped round " .. laps .. " times, now at " .. tostring(WF.stepIndex) .. ", still on loop: " .. tostring(WF.guide == g) .. "\\n")
said = {} ; slash("farm off")
out("/wf farm off -> [" .. tostring(WF.guide and WF.guide.key) .. "] pin=" .. tostring(WF.char.pin) .. " chat: " .. tostring(said[#said]) .. "\\n")
said = {} ; slash("farm off") ; out("/wf farm off again -> " .. tostring(said[#said]) .. "\\n")
`;
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
