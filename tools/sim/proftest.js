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
set('SUB', process.env.HERE || ''); set('ZONES', process.env.ZONES || ''); set('ACCEPT', process.env.ACCEPT || ''); set('LOGCAP', process.env.LOGCAP || '25'); set('OBJS', process.env.OBJS || ''); set('GROUP', process.env.GROUP || ''); set('SEE', process.env.SEE || ''); set('RISE', process.env.RISE || ''); set('POS', process.env.POS || ''); set('REP', process.env.REP || ''); set('DUMPKEY', process.env.DUMPKEY || ''); set('DUMPFROM', process.env.DUMPFROM || '1'); set('DUMPTO', process.env.DUMPTO || '9999'); set('HINTS', process.env.HINTS || ''); set('TAGELITE', process.env.TAGELITE || ''); set('NOADOPT', process.env.NOADOPT || ''); set('UNPIN', process.env.UNPIN || ''); set('READYQ', process.env.READYQ || ''); set('MANUAL', process.env.MANUAL || ''); set('DONEQ', process.env.DONEQ || ''); set('LOGQ', process.env.LOGQ || ''); set('VARIANT', process.env.VARIANT || 'classic'); set('ROUTECHECK', process.env.ROUTECHECK || ''); set('SKILLS', process.env.SKILLS || ''); set('WORD', process.env.WORD || 'weaponsmith'); set('QID', process.env.QID || '');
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
local function flush() for _, m in ipairs(said) do out("    chat: " .. m .. "\\n") end said = {} end
local function show(label)
  WF.skillCache = nil
  WF:Refresh()
  out(label .. " -> [" .. tostring(WF.guide and WF.guide.key) .. "] " .. tostring(WF.step and WF.step.t) .. ": " .. tostring(WF.step and WF.step.text) .. "\\n")
  flush()
end
local ranks = {}
for k, v in SKILLS:gmatch("(%d+):(%d+)") do ranks[tonumber(k)] = tonumber(v) end
function GetProfessions() local idx = {} for k in pairs(ranks) do idx[#idx + 1] = k end table.sort(idx) return unpack(idx) end
function GetProfessionInfo(k) return WF.PROF_NAME[k], nil, ranks[k], 300, 0, 0, k end
ERR_LEARN_RECIPE_S = "You have learned how to create a new item: %s."
local od = {}
C_QuestLog.GetQuestObjectives = function(id)
  if not log[id] then return nil end
  local o = {}
  for _, n in ipairs({ "Moonsteel Broadsword", "Massive Iron Axe", "Heavy Mithril Axe", "Big Black Mace" }) do
    o[#o + 1] = { text = n .. ": " .. (od[n] and "4/4" or "0/4"), finished = od[n] or false }
  end
  return o
end
local slash = SlashCmdList.WAYFARER
replan()
if os.getenv("WALK") then
  -- Play every profession chapter of this faction to its end.
  for k in pairs(ranks) do ranks[k] = 300 end
  for _, id in ipairs({ 164, 165, 202, 129, 356, 185 }) do ranks[id] = 300 end
  local bad = 0
  for _, e in ipairs(WF:ProfList()) do
    local g = e.g
    for k in pairs(log) do log[k] = nil end
    for k in pairs(completed) do completed[k] = nil end
    for k in pairs(WF.manual) do WF.manual[k] = nil end
    WF:PinChapter(g.key) ; said = {}
    local n, seen = 0, {}
    while WF.guide == g and n < 200 do
      n = n + 1
      local s, i = WF.step, WF.stepIndex
      if not s then break end
      local key = g.key .. ":" .. i
      if seen[key] and seen[key] > 3 then out("  STUCK " .. g.key .. " at step " .. i .. " " .. s.t .. ": " .. s.text .. "\\n") bad = bad + 1 break end
      seen[key] = (seen[key] or 0) + 1
      local id = s.qs and s.qs[1] or s.q
      if s.t == "accept" then log[id] = "open"
      elseif s.t == "do" then log[id] = "done"
      elseif s.t == "turnin" then log[id] = nil ; completed[id] = true
      else WF:Skip() end
      WF:Refresh()
    end
    local done = WF.guide ~= g
    if not done then bad = bad + 1 end
    out(string.format("  %-26s %2d steps, %s\\n", g.key, n, done and "walked to the end" or "DID NOT FINISH"))
  end
  out(bad == 0 and "all profession chapters walk to the end\\n" or (bad .. " PROBLEMS\\n"))
  os.exit(0)
end
out("choose list for 82662: " .. tostring(WF.choose and WF.choose[82662]) .. "\\n")
out("profession chapters for " .. P_FACTION .. ": " .. #WF:ProfList() .. "\\n")
slash("prof") ; out("/wf prof:\\n") ; flush()
local Q1 = tonumber(QID)
if os.getenv("HINT") then
  log[Q1] = "open" ; replan()
  WF:ProfHint() ; out("hint with the quest in the log, not on the chapter:\\n") ; flush()
  log[Q1] = nil
end
slash("prof " .. WORD) ; show("/wf prof " .. WORD)
ranks[164] = 200 ; show("Blacksmithing reaches 200")
log[Q1] = "open" ; show("accepted " .. Q1)
local function learn(n) WF:RecipeMessage(ERR_LEARN_RECIPE_S:format(n)) end
learn("Moonsteel Broadsword") ; show("learned Moonsteel Broadsword")
if P_FACTION == "Horde" then learn("Heavy Mithril Axe") ; show("learned Heavy Mithril Axe") end
learn("Big Black Mace") ; show("learned Big Black Mace only")
learn("Heavy Mithril Axe") ; show("learned Heavy Mithril Axe too")
od["Massive Iron Axe"] = true ; show("has 4 Massive Iron Axes (bought, no plans)")
log[Q1] = "done" ; show("all 12 weapons in the bags")
log[Q1] = nil ; completed[Q1] = true ; show("handed in")
WF:Reevaluate(true) ; show("after re-evaluating")
`;
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
