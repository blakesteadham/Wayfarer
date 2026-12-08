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
-- EARLYZONE
if UNPIN ~= "" then local z = "Area" .. (ZONES:match("%d+") or "") ; function GetRealZoneText() return z end ; local said = {} ; SAID = said ; function WF:Print(m) said[#said + 1] = tostring(m) end end
for q in DONEQ:gmatch("%d+") do completed[tonumber(q)] = true end
for q in LOGQ:gmatch("%d+") do log[tonumber(q)] = "open" end
for q in READYQ:gmatch("%d+") do log[tonumber(q)] = "done" end
for k in MANUAL:gmatch("[^,]+") do WF.manual[k] = true end
replan()
local function show(label) out(label .. " -> [" .. tostring(WF.guide and WF.guide.title) .. "] " .. tostring(WF.step and WF.step.text) .. "\\n") end
local zone, clock = "", 100
function GetRealZoneText() return zone end
function GetTime() return clock end
function GetSubZoneText() return SUB end
local first = true
for z in ZONES:gmatch("[^,]+") do
  zone = "Area" .. z ; clock = clock + 60
  if first then WF.adoptNow = true ; WF:Refresh() ; show("log in standing in area " .. z) ; first = false
  else WF:Refresh() ; show("ride on into area " .. z) end
end
if ACCEPT ~= "" then
  log[tonumber(ACCEPT)] = "open" ; WF:SettleByQuest(1, tonumber(ACCEPT)) ; WF:Refresh() ; show("pick up quest " .. ACCEPT .. " there")
end
WF.adoptNow = true ; WF:Refresh() ; show("press Re-evaluate there")
if UNPIN ~= "" then
  local said = SAID
  out("after the chosen chapter runs out -> [" .. tostring(WF.guide and WF.guide.title) .. "] " .. tostring(WF.step and WF.step.text) .. "\\n")
  for _, m in ipairs(said) do out("  chat: " .. m .. "\\n") end
  os.exit(0)
end
-- SEE: quest givers whose windows are opened, in order: "Name:id,id|Name:" (nothing offered) or "Name:+" (a hand-in waiting)
if SEE ~= "" then
  local keep = WF.Print
  function WF:Print(m) out("  chat: " .. tostring(m) .. "\\n") end
  for part in SEE:gmatch("[^|]+") do
    local npc, list = part:match("^(.-):(.*)$")
    local ids = {}
    for q in list:gmatch("%d+") do ids[tonumber(q)] = true end
    local ok, err = pcall(WF.SeeOffers, WF, npc, ids, {}, list:find("+", 1, true) ~= nil)
    if not ok then out("SeeOffers ERROR: " .. tostring(err) .. "\\n") end
    WF:Refresh()
    out("after opening " .. npc .. " -> " .. (WF.step and ("#" .. tostring(WF.stepIndex) .. " " .. tostring(WF.step.text or WF.step.name)) or "nothing") .. "\\n")
  end
  if RISE ~= "" then
    -- RISE: "faction:standing" the standing goes up to
    pcall(WF.StandingCheck, WF)
    local f, r = RISE:match("(%d+):(%d+)")
    local rep = { [tonumber(f)] = tonumber(r) }
    C_Reputation = { GetFactionDataByID = function(id) return rep[id] and { reaction = rep[id], currentStanding = 0 } or nil end }
    local ok, err = pcall(WF.StandingCheck, WF)
    if not ok then out("StandingCheck ERROR: " .. tostring(err) .. "\\n") end
    WF:Refresh()
    out("after the standing rose -> " .. (WF.step and ("#" .. tostring(WF.stepIndex) .. " " .. tostring(WF.step.text or WF.step.name)) or "nothing") .. "\\n")
  end
  WF.Print = keep
end
out("chapters: ")
for _, g in ipairs(WF.chapters) do out(g.key .. " ") end
out("\\n")
local hasT05 = false
for _, g in ipairs(WF.chapters) do if g.key:match("^T05") then hasT05 = true end end
out("T05 in route: " .. tostring(hasT05) .. "\\n")
if PIN == "" then os.exit(0) end
if os.getenv and false then end
if ROUTECHECK ~= "" then
  WF:Refresh()
  local s = WF.step
  out("step: " .. tostring(s and s.text) .. " indoors=" .. tostring(s and s.indoors) .. "\\n")
  function GetRealZoneText() return ROUTECHECK end
  local r2 = WF:Route()
  function GetRealZoneText() return "Area46" end
  function GetTime() return 999999 end
  local r1 = WF:Route()
  out("outside: " .. tostring(r1 and #r1) .. " legs; inside " .. ROUTECHECK .. ": " .. tostring(r2 and #r2) .. "\\n")
  os.exit(0)
end
local n, lastKey, same, steps = 0, nil, 0, 0
local gaveForever = {}
while WF.step and WF.guide and WF.guide.key == PIN and n < 2000 do
  n = n + 1
  local s, g = WF.step, WF.guide
  local k = g.key .. ":" .. WF.stepIndex
  if k == lastKey then same = same + 1 else same = 0 end
  lastKey = k
  if same > 3 then out("STUCK at " .. k .. " " .. tostring(s.t) .. " " .. tostring(s.q) .. " " .. tostring(s.text) .. "\\n") break end
  if VERBOSE ~= "" then out(string.format("%3d %-7s %-6s %-5s %s%s\\n", WF.stepIndex, s.t, tostring(WF:QID(s)), tostring(s.az or ""), tostring(s.text), s.indoors and (" [in " .. s.indoors .. "]") or "")) end
  steps = steps + 1
  if not s.q and s.name then
    named = (named or 0) + 1
    WF:Skip()
  elseif s.t == "accept" then
    local id = (s.qs and VARIANT == "forever") and s.qs[#s.qs] or s.q
    local ok, why = offered(id)
    if not ok then out("REFUSED " .. id .. " " .. why .. " at " .. k .. "\\n") break end
    log[id] = "open"
  elseif s.t == "do" then
    local id = WF:QID(s)
    if not log[id] then out("DO WITHOUT QUEST " .. tostring(id) .. " at " .. k .. "\\n") break end
    log[id] = "done"
  elseif s.t == "turnin" then
    local id = WF:QID(s)
    if not log[id] then out("TURNIN WITHOUT QUEST " .. tostring(id) .. " at " .. k .. "\\n") break end
    log[id] = nil; completed[id] = true
  else
    WF:Skip()
  end
  WF:Refresh()
end
local left = {} for id in pairs(log) do left[#left + 1] = id end
out(string.format("%s %s %s %s: %d steps walked (" .. tostring(named or 0) .. " found by title), %d left in log, now on [%s] %s\\n", P_FACTION, P_RACE, P_CLASS, VARIANT, steps, #left,
  tostring(WF.guide and WF.guide.key), tostring(WF.step and WF.step.text)))
`;
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
