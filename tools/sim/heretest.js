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
set('SUB', process.env.HERE || ''); set('ZONES', process.env.ZONES || ''); set('ACCEPT', process.env.ACCEPT || ''); set('LOGCAP', process.env.LOGCAP || '25'); set('OBJS', process.env.OBJS || ''); set('GROUP', process.env.GROUP || ''); set('SEE', process.env.SEE || ''); set('RISE', process.env.RISE || ''); set('POS', process.env.POS || ''); set('REP', process.env.REP || ''); set('DUMPKEY', process.env.DUMPKEY || ''); set('DUMPFROM', process.env.DUMPFROM || '1'); set('DUMPTO', process.env.DUMPTO || '9999'); set('HINTS', process.env.HINTS || ''); set('TAGELITE', process.env.TAGELITE || ''); set('NOADOPT', process.env.NOADOPT || ''); set('UNPIN', process.env.UNPIN || ''); set('READYQ', process.env.READYQ || ''); set('MANUAL', process.env.MANUAL || ''); set('DONEQ', process.env.DONEQ || ''); set('LOGQ', process.env.LOGQ || '');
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
  local pre = d[8]
  if pre then
    if pre[1] and #pre[1] > 0 then
      local ok = false
      for _, q in ipairs(pre[1]) do if completed[q] then ok = true end end
      if not ok then return false, "prereq" end
    end
    for _, q in ipairs(pre[2] or {}) do if not completed[q] then return false, "prereq" end end
  end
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
-- NEXT8: play the next few steps forward as the game would
do
  local shown = 0
  for _ = 1, 12 do
    WF.adoptNow = (shown == 0 and NOADOPT == "") or nil ; if NOADOPT ~= "" then WF.char.cur = nil end ; WF:Refresh()
    local st, g = WF.step, WF.guide
    if not st then break end
    out(string.format("  %d. [%s] %s (%s%s)\\n", shown + 1, (g.title or g.key):sub(1, 34), tostring(st.text):sub(1, 70), tostring(st.t), st.q and (" q" .. st.q) or ""))
    if HINTS ~= "" then
      local ok, hints = pcall(WF.StepHints, WF, st)
      if not ok then out("       hint ERROR: " .. tostring(hints) .. "\\n") else for _, h in ipairs(hints) do out("       hint: " .. tostring(h):sub(1, 150) .. "\\n") end end
      local ok2, also = pcall(WF.AlsoHereList, WF)
      if ok2 and also then for _, e in ipairs(also) do out("       while you're here: " .. tostring(e.name) .. "\\n") end elseif not ok2 then out("       also ERROR: " .. tostring(also) .. "\\n") end
    end
    shown = shown + 1
    WF.manual[g.key .. ":" .. WF.stepIndex] = true
    if st.t == "accept" and st.q then log[st.q] = "open" elseif st.t == "turnin" and st.q then log[st.q] = nil ; completed[st.q] = true elseif st.t == "do" and st.q then log[st.q] = "done" end
  end
end
do
  local said = {}
  local keep = WF.Print
  function WF:Print(m) said[#said + 1] = tostring(m) end
  local ok, err = pcall(WF.EliteNotice, WF)
  WF.Print = keep
  if not ok then out("notice ERROR: " .. tostring(err) .. "\\n") end
  for _, m in ipairs(said) do out("chat at login: " .. m .. "\\n") end
end
if DUMPKEY ~= "" then
  for _, g in ipairs(WF.chapters) do
    if g.key == DUMPKEY then
      out("DUMP " .. g.key .. " " .. tostring(g.title) .. " steps " .. #g.steps .. "\\n")
      for i = tonumber(DUMPFROM), math.min(#g.steps, tonumber(DUMPTO)) do
        local st = g.steps[i]
        out(string.format("  %3d %-7s %-7s %s %s,%s  %s%s%s%s\\n", i, tostring(st.t), tostring(st.q or ""), tostring(st.zone or ""), tostring(st.x or ""), tostring(st.y or ""),
          tostring(st.text or st.name or ""):sub(1, 90), st.opt and " [opt]" or "", st.elite and " [elite]" or "", WF:IsDone(g, i) and " (done)" or ""))
      end
    end
  end
end
out("chapters with something to do, in order:\\n")
for _, g in ipairs(WF.chapters) do
  local n, firstTxt = 0, nil
  for i, st in ipairs(g.steps) do local ok, d = pcall(WF.IsDone, WF, g, i) if ok and not d then n = n + 1 firstTxt = firstTxt or st.text end end
  if n > 0 then out(string.format("  %-52s %3d steps%s\\n", (g.title or g.key):sub(1, 52), n, WF:Behind(g) and "  (behind)" or "")) end
end
os.exit(0)
local dungeons = 0
local taken, turned, refused, refusedWhy, skips, n = 0, 0, 0, {}, 0, 0
local chapterLog, lastChapter, lastLevel = {}, nil, level
local lastKey, same = nil, 0
local logPeak = 0
while WF.step and n < 20000 do
  n = n + 1
  local s, g = WF.step, WF.guide
  local k = g.key .. ":" .. WF.stepIndex
  if k == lastKey then same = same + 1 else same = 0 end
  lastKey = k
  if same > 3 then out("STUCK at " .. k .. " " .. tostring(s.t) .. " " .. tostring(s.q) .. " " .. tostring(s.text) .. "\\n") break end
  if g ~= lastChapter then
    lastChapter = g
    chapterLog[#chapterLog + 1] = string.format("  L%-4.1f %s", level + frac, g.title or g.key)
  end
  if VERBOSE ~= "" then out(string.format("L%.1f %-28s %-7s %s %s\\n", level + frac, (g.title or ""):sub(1, 28), s.t, tostring(s.q or ""), tostring(s.text))) end
  if (s.t == "accept" or s.t == "do" or s.t == "turnin") and type(s.q) ~= "number" then
    skips = skips + 1; WF:Skip()
  elseif s.t == "accept" then
    local ok, why = offered(s.q)
    if ok then
      log[s.q] = "open"; taken = taken + 1
      local c = 0 for _ in pairs(log) do c = c + 1 end
      if c > logPeak then logPeak = c end
    else
      refused = refused + 1; refusedWhy[why] = (refusedWhy[why] or 0) + 1
      WF:Defer()
    end
  elseif s.t == "do" then
    log[s.q] = "done"
  elseif s.t == "turnin" then
    log[s.q] = nil; completed[s.q] = true; turned = turned + 1
    local d = Q[s.q]
    local ql = d and d[2] or level
    local gain = 1 / (3 + level / 5)
    if ql < level - 3 then gain = gain * 0.6 end
    if d and d[5] > 0 then gain = gain * 0.3 end
    frac = frac + gain
    while frac >= 1 and level < 60 do frac = frac - 1; level = level + 1 end
  elseif s.gate and RUN ~= "" then
    dungeons = dungeons + 1
    WF:RunDungeon()
  else
    if s.run then for _, st in ipairs(g.steps) do if st.t == "do" and log[st.q] then log[st.q] = "done" end end end
    skips = skips + 1
    WF:Skip()
  end
  if level ~= lastLevel or n % 40 == 0 then lastLevel = level; replan() else WF:Refresh() end
end
replan()
local left = 0 for _ in pairs(log) do left = left + 1 end
out(string.format("%s %s %s: ended level %d after %d steps; %d quests taken, %d handed in, %d not on offer when reached (%s), %d notes, %d left in log, log peak %d%s\\n",
  P_FACTION, P_RACE, P_CLASS, level, n, taken, turned, refused,
  (function() local t = {} for k2, v in pairs(refusedWhy) do t[#t + 1] = k2 .. " " .. v end return table.concat(t, ", ") end)(),
  skips, left, logPeak, WF.step and " (STOPPED EARLY)" or ""))
if LEFT ~= "" then out("FINAL step " .. tostring(WF.step and WF.step.text) .. " n=" .. n .. " chapters " .. #WF.chapters .. "\\n") for _, g in ipairs(WF.chapters) do out("  CH " .. tostring(g.title) .. "\\n") end end
if LEFT ~= "" then for id in pairs(log) do out("LEFT " .. id .. " " .. tostring(log[id]) .. " " .. tostring(Q[id] and Q[id][1]) .. " ender " .. tostring(Q[id] and Q[id][7] and Q[id][7][1]) .. "\\n") end end
if VERBOSE == "" then out(table.concat(chapterLog, "\\n") .. "\\n") end
`;
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
