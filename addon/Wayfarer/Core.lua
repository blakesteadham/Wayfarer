-- Wayfarer: core state, map math, step logic.
local ADDON, WF = ...
_G.Wayfarer = WF

WF.guides = {}
WF.zoneIDs = {}

local defaults = {
    auto = true,      -- auto accept / turn in quests
    free = false,     -- ignore the guide, point at the tracked quest
    mapLine = true,   -- path line on the world map
    miniLine = true,  -- dotted trail on the minimap
    pathing = false,  -- experimental: route along ground you have walked before
    skipGrey = true,  -- leave out quests that are grey to you
    looseEnds = true, -- fold in quests from your log that the route does not cover
    record = true,    -- log where quests are accepted / turned in
    arrive = 3,       -- yards from the target before the arrow becomes the "here" marker
    locked = false,
    chars = {},       -- per-character state (steps skipped by hand)
    idFix = {},       -- guide quest ID -> ID the client actually uses
    log = {},         -- recorder output
}

WF.version = "0.14.0"

function WF:Print(msg)
    print("|cff66ccffWayfarer:|r " .. tostring(msg))
end

-- Error capture: Wayfarer's own errors are stored in saved variables so
-- they can be read from disk after a reload.
local seen = {}
local function onError(e)
    e = tostring(e)
    local first = e:match("^[^\n]*")
    if seen[first] then return e end
    return e .. "\n" .. (debugstack and debugstack(2, 8, 0) or "")
end
function WF:LogError(e)
    local first = tostring(e):match("^[^\n]*")
    if seen[first] then return end
    seen[first] = true
    local db = self.db or WayfarerDB
    if not db then return end
    db.errors = db.errors or {}
    if #db.errors < 20 then
        db.errors[#db.errors + 1] = date("%H:%M:%S") .. " " .. tostring(e)
    end
    self:Print("|cffff5555error captured|r: " .. first)
end
function WF.safe(fn)
    return function(...)
        local ok, err = xpcall(fn, onError, ...)
        if not ok then WF:LogError(err) end
    end
end

-- Call an API that may not exist in this client; returns nil on any failure.
local function results(ok, ...)
    if ok then return ... end
end
local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    return results(pcall(fn, ...))
end
WF.try = try

---------------------------------------------------------------------------
-- Map helpers. Everything goes through world coordinates so it does not
-- matter which map the client thinks you are standing on.
---------------------------------------------------------------------------

local function rootMap()
    local id = C_Map.GetBestMapForUnit("player")
    local guard = 0
    while id and guard < 12 do
        local info = C_Map.GetMapInfo(id)
        if not info or not info.parentMapID or info.parentMapID == 0 then return id end
        id = info.parentMapID
        guard = guard + 1
    end
    return id
end

local function buildZoneIndex()
    local root = rootMap()
    if not root then return end
    local kids = try(C_Map.GetMapChildrenInfo, root, nil, true)
    if not kids then return end
    for _, info in ipairs(kids) do
        -- Prefer real zones (mapType 3) when two maps share a name.
        if info.name and (not WF.zoneIDs[info.name] or info.mapType == 3) then
            WF.zoneIDs[info.name] = info.mapID
        end
    end
end

local triedZone = {}
function WF:ZoneID(name)
    if not name then return nil end
    if not self.zoneIDs[name] and not triedZone[name] then
        triedZone[name] = true
        buildZoneIndex()
    end
    return self.zoneIDs[name]
end

-- Returns continentID, north, west for a map position.
function WF:ToWorld(mapID, x, y)
    if not mapID or not x then return nil end
    local cont, pos = try(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if not pos then return nil end
    local a, b = pos:GetXY()
    return cont, a, b
end

function WF:PlayerWorld()
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return nil end
    local pos = C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    return self:ToWorld(map, x, y)
end

-- Zone-level map name and 0-100 coordinates, used by the recorder.
function WF:PlayerZonePos()
    local map = C_Map.GetBestMapForUnit("player")
    local guard = 0
    while map and guard < 6 do
        local info = C_Map.GetMapInfo(map)
        if not info then return nil end
        if info.mapType <= 3 or not info.parentMapID or info.parentMapID == 0 then
            local pos = C_Map.GetPlayerMapPosition(map, "player")
            if not pos then return info.name end
            local x, y = pos:GetXY()
            return info.name, x * 100, y * 100
        end
        map = info.parentMapID
        guard = guard + 1
    end
end

---------------------------------------------------------------------------
-- Quest helpers
---------------------------------------------------------------------------

local function inLog(id)
    return id and C_QuestLog.GetLogIndexForQuestID(id) ~= nil
end

local function turnedIn(id)
    return id and C_QuestLog.IsQuestFlaggedCompleted(id) or false
end

local function ready(id)
    if not id then return false end
    if try(C_QuestLog.IsComplete, id) then return true end
    if try(C_QuestLog.ReadyForTurnIn, id) then return true end
    return false
end

-- Resolve a step to the quest ID the client uses. Steps normally carry a
-- Classic quest ID (q). If Forever renumbered it, or the step only has a
-- name (new Forever quests), find it in the log by title and remember it.
-- notq lists IDs, or keys of other steps, that share the title but are a
-- different part of the chain.
function WF:QID(step)
    if step.exact then return step.q end -- generated steps: the ID is the fact
    local k = step.q or (step.key and ("k:" .. step.key)) or (step.name and ("n:" .. step.name))
    if not k then return nil end
    local fix = self.db.idFix[k]
    if fix then return fix end
    if step.q and (inLog(step.q) or turnedIn(step.q) or not step.name) then return step.q end
    if not step.name then return step.q end
    local n = try(C_QuestLog.GetNumQuestLogEntries) or 0
    for i = 1, n do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.title == step.name and info.questID then
            local excluded = false
            for _, e in ipairs(step.notq or {}) do
                local other = type(e) == "number" and e or self.db.idFix["k:" .. e]
                if other == info.questID then excluded = true end
            end
            if not excluded then
                self.db.idFix[k] = info.questID
                return info.questID
            end
        end
    end
    return step.q
end

-- Every objective of a quest, one per line, finished ones in green.
function WF:ObjectiveLines(id)
    local objs = id and try(C_QuestLog.GetQuestObjectives, id)
    if not objs or #objs == 0 then return nil end
    local lines = {}
    for _, o in ipairs(objs) do
        local text = o.text and o.text:match("^%s*(.-)%s*$") or ""
        if text ~= "" then
            lines[#lines + 1] = o.finished and ("|cff55dd55" .. text .. "|r") or text
        end
    end
    if #lines == 0 then return nil end
    return table.concat(lines, "\n")
end

-- Is the single objective a step points at finished? Matched by its text
-- when the client has it, otherwise by its position in the quest.
function WF:ObjectiveDone(id, step)
    local objs = id and try(C_QuestLog.GetQuestObjectives, id)
    if not objs then return false end
    if step.objText then
        for _, o in ipairs(objs) do
            if o.text and o.text:find(step.objText, 1, true) then return o.finished and true or false end
        end
    end
    local o = step.obj and objs[step.obj]
    return (o and o.finished) and true or false
end

function WF:Objectives(id)
    local objs = id and try(C_QuestLog.GetQuestObjectives, id)
    if not objs then return nil end
    for _, o in ipairs(objs) do
        if o.text and not o.finished then return o.text end
    end
end

-- Maps from where you stand up to the zone level.
local function zoneChain()
    local out, map, guard = {}, C_Map.GetBestMapForUnit("player"), 0
    while map and map ~= 0 and guard < 6 do
        out[#out + 1] = map
        local info = C_Map.GetMapInfo(map)
        if not info or info.mapType <= 3 then break end
        map = info.parentMapID
        guard = guard + 1
    end
    return out
end

-- Ask the game where a quest's next objective is. Different client builds
-- expose this through different calls, so try each one.
local function lookupQuestPos(id)
    for _, map in ipairs(zoneChain()) do
        local x, y = try(C_QuestLog.GetNextWaypointForMap, id, map)
        if x and y then return map, x, y, "GetNextWaypointForMap" end
        local list = try(C_QuestLog.GetQuestsOnMap, map)
        if list then
            for _, q in ipairs(list) do
                if q.questID == id and q.x and q.y then return map, q.x, q.y, "GetQuestsOnMap" end
            end
        end
    end
    local map, x, y = try(C_QuestLog.GetNextWaypoint, id)
    if map and x and y then return map, x, y, "GetNextWaypoint" end
end

-- Closest quest in your log that the game marks on the current zone map.
local function nearestOnMap()
    local pc, pn, pw = WF:PlayerWorld()
    if not pc then return nil end
    local best, bestD
    for _, map in ipairs(zoneChain()) do
        local list = try(C_QuestLog.GetQuestsOnMap, map)
        if list then
            for _, q in ipairs(list) do
                if q.questID and q.x and q.y and C_QuestLog.GetLogIndexForQuestID(q.questID) then
                    local c, n, w = WF:ToWorld(map, q.x, q.y)
                    if c == pc then
                        local d = (n - pn) ^ 2 + (w - pw) ^ 2
                        if not bestD or d < bestD then best, bestD = q.questID, d end
                    end
                end
            end
        end
    end
    return best
end

local cache = {}
function WF:QuestPos(id)
    if not id then return nil end
    local now = GetTime()
    if cache.id ~= id or now - (cache.t or 0) > 1 then
        cache.id, cache.t = id, now
        cache.map, cache.x, cache.y, cache.src = lookupQuestPos(id)
    end
    return cache.map, cache.x, cache.y, cache.src
end

local function names(tbl, ...)
    local out = {}
    if type(tbl) ~= "table" then return "none" end
    for k, v in pairs(tbl) do
        if type(k) == "string" and type(v) == "function" then
            for i = 1, select("#", ...) do
                if k:find((select(i, ...))) then out[#out + 1] = k break end
            end
        end
    end
    table.sort(out)
    return #out > 0 and table.concat(out, ", ") or "none"
end

-- Prints a diagnostic report and saves it. Addons cannot write files
-- directly; the game writes saved variables to disk on reload, so the
-- report goes there and the UI reloads to flush it.
-- A snapshot of this character for route planning: where it is, what is in
-- its quest log (with progress), and which quests it has already finished.
function WF:Snapshot()
    local snap = { when = date("%Y-%m-%d %H:%M:%S") }
    local zone, x, y = self:PlayerZonePos()
    snap.who = string.format("%s|%s|%s|%s|level %d|xp %d/%d|rested %d", UnitName("player") or "?",
        GetRealmName() or "?", tostring((select(2, UnitRace("player")))), tostring((select(2, UnitClass("player")))),
        UnitLevel("player"), UnitXP("player") or 0, UnitXPMax("player") or 0, (GetXPExhaustion and GetXPExhaustion()) or 0)
    snap.where = string.format("%s|%.1f|%.1f|subzone %s|hearth %s", zone or "?", x or 0, y or 0,
        tostring(GetSubZoneText and GetSubZoneText() or ""), tostring(GetBindLocation and GetBindLocation() or "?"))
    local log = {}
    local n = try(C_QuestLog.GetNumQuestLogEntries) or 0
    for i = 1, n do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if info.isHeader then
                log[#log + 1] = "H|" .. tostring(info.title)
            elseif info.questID then
                local id = info.questID
                local parts = {}
                local objs = try(C_QuestLog.GetQuestObjectives, id)
                for _, o in ipairs(objs or {}) do
                    parts[#parts + 1] = (o.finished and "[x] " or "[ ] ") .. tostring(o.text)
                end
                local ready = try(C_QuestLog.IsComplete, id) or try(C_QuestLog.ReadyForTurnIn, id)
                log[#log + 1] = string.format("Q|%d|L%s|%s|%s|group %s|%s", id, tostring(info.level), tostring(info.title),
                    ready and "READY" or "open", tostring(info.suggestedGroup or 0), table.concat(parts, " ; "))
            end
        end
    end
    snap.log = log
    local done = try(C_QuestLog.GetAllCompletedQuestIDs)
    snap.done = done and table.concat(done, ",") or "unavailable"
    self.db.snapshots = self.db.snapshots or {}
    self.db.snapshots[(UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")] = snap
    return #log
end

function WF:Debug(noReload)
    local lines = {}
    local p = function(k, v)
        local line = k .. ": " .. tostring(v)
        lines[#lines + 1] = line
        self:Print(line)
    end
    local ok, err = xpcall(function()
    p("version", self.version)
    p("build", table.concat({ tostringall(GetBuildInfo()) }, " "))
    local map = C_Map.GetBestMapForUnit("player")
    local info = map and C_Map.GetMapInfo(map)
    p("map", tostring(map) .. " " .. tostring(info and info.name) .. " type " .. tostring(info and info.mapType)
        .. " parent " .. tostring(info and info.parentMapID))
    local chain = {}
    for _, m in ipairs(zoneChain()) do chain[#chain + 1] = m end
    p("zone chain", table.concat(chain, " > "))
    local cont, n, w = self:PlayerWorld()
    p("world pos", tostring(cont) .. " " .. tostring(n) .. " " .. tostring(w))
    local zn, zx, zy = self:PlayerZonePos()
    p("zone pos", tostring(zn) .. " " .. tostring(zx) .. " " .. tostring(zy))
    p("facing", GetPlayerFacing())
    p("level", UnitLevel("player"))
    p("faction/race/class", tostring(UnitFactionGroup("player")) .. " " .. tostring((select(2, UnitRace("player"))))
        .. " " .. tostring((select(2, UnitClass("player")))))
    p("step", self.stepIndex and (self.stepIndex .. " " .. tostring(self.step.text)) or "none")
    p("guide", self.guide and self.guide.key or "none")
    p("quest log snapshot entries", self:Snapshot())
    local nq = 0
    for _ in pairs(self.Q or {}) do nq = nq + 1 end
    p("quest facts loaded", nq)
    p("last re-evaluation", self.lastEval)
    p("C_Map.GetAreaInfo", type(C_Map.GetAreaInfo) .. " / area 1 = " .. tostring(self:AreaZone(1)))
    -- Generated chapters name zones by area ID: list any the client cannot place on a map.
    local titles, badArea, nGen, nSteps = {}, {}, 0, 0
    for _, g in ipairs(self.chapters or {}) do
        if #titles < 12 then titles[#titles + 1] = g.title or g.key end
        if g.gen then
            nGen = nGen + 1
            for _, st in ipairs(g.steps) do
                nSteps = nSteps + 1
                if st.az and not (st.zone and self:ZoneID(st.zone)) then
                    badArea[st.az] = tostring(self:AreaZone(st.az))
                end
            end
        end
    end
    local bad = {}
    for az, name in pairs(badArea) do bad[#bad + 1] = az .. "=" .. name end
    p("chapters in play", #(self.chapters or {}) .. " (" .. nGen .. " generated, " .. nSteps .. " steps): " .. table.concat(titles, " | "))
    p("areas with no map", #bad == 0 and "none" or table.concat(bad, ", "))
    p("flight paths remembered", self.char and self.char.taxi and #self.char.taxi or 0)
    p("blocked actions recorded", self.db.blocked and #self.db.blocked or 0)
    p("dungeon", self.dng and (self.dng.name .. " step " .. tostring(self.dngIndex)) or "none")
    p("dungeon log lines", self.db.dlog and #self.db.dlog or 0)
    p("race token", tostring((select(2, UnitRace("player")))) .. " / log full " .. tostring(self:LogFull()))
    p("walked-ground nodes on this continent", self.Nav:Count(cont))
    p("last path result", self.Nav.lastResult)
    p("path in use", self.navActive)
    local r = self:Route()
    local legs = {}
    for _, pt in ipairs(r or {}) do legs[#legs + 1] = pt.via and (pt.via.label or "checkpoint") or "target" end
    p("route", #legs > 0 and table.concat(legs, " > ") or "none")
    p("world map overlay", (self.mapLine and "built" or "not built") .. ", WorldMapFrame " .. type(WorldMapFrame)
        .. ", canvas " .. tostring(WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas() ~= nil))
    local ms = self.mapStats
    if ms then
        local parts = {}
        for _, k in ipairs({ "ticks", "open", "w", "h", "cs", "player", "route", "hit", "miss", "lines", "markers",
            "level", "canvasLevel", "visible", "children", "topChild" }) do
            parts[#parts + 1] = k .. "=" .. tostring(ms[k])
        end
        p("world map last draw", table.concat(parts, " "))
    end
    p("C_Map.GetMapRectOnMap", type(C_Map.GetMapRectOnMap))
    p("C_Map.GetMapPosFromWorldPos", type(C_Map.GetMapPosFromWorldPos))
    p("Elwynn Forest map id", self:ZoneID("Elwynn Forest"))
    p("CreateLine", type(UIParent.CreateLine))
    p("C_QuestLog map/waypoint funcs", names(C_QuestLog, "Way", "Map", "POI", "Zone"))
    p("C_SuperTrack funcs", names(C_SuperTrack, "."))
    p("C_QuestLog.GetQuestObjectives", type(C_QuestLog.GetQuestObjectives))
    p("QuestPOIGetIconInfo", type(QuestPOIGetIconInfo))
    p("GetQuestPOIs", type(GetQuestPOIs))
    p("supertracked", C_SuperTrack and try(C_SuperTrack.GetSuperTrackedQuestID))
    p("watches", try(C_QuestLog.GetNumQuestWatches))
    p("log entries", try(C_QuestLog.GetNumQuestLogEntries))
    local id = self.step and self:QID(self.step) or self:FreeQuest()
    p("quest", tostring(id) .. " " .. tostring(id and try(C_QuestLog.GetTitleForQuestID, id)))
    if id then
        local qm, qx, qy, src = lookupQuestPos(id)
        p("quest pos", tostring(qm) .. " " .. tostring(qx) .. " " .. tostring(qy) .. " via " .. tostring(src))
        p("GetNextWaypoint", table.concat({ tostringall(try(C_QuestLog.GetNextWaypoint, id)) }, " "))
        p("IsOnMap", table.concat({ tostringall(try(C_QuestLog.IsOnMap, id)) }, " "))
        p("QuestPOIGetIconInfo result", table.concat({ tostringall(try(QuestPOIGetIconInfo, id)) }, " "))
        local idx = try(C_QuestLog.GetLogIndexForQuestID, id)
        local qi = idx and try(C_QuestLog.GetInfo, idx)
        if qi then
            p("log info", "isOnMap " .. tostring(qi.isOnMap) .. " hasLocalPOI " .. tostring(qi.hasLocalPOI)
                .. " level " .. tostring(qi.level))
        end
        p("objective", self:Objectives(id))
    end
    for _, m in ipairs(zoneChain()) do
        local list = try(C_QuestLog.GetQuestsOnMap, m)
        local ids = {}
        if list then
            for _, q in ipairs(list) do
                ids[#ids + 1] = tostring(q.questID) .. "@" .. string.format("%.2f,%.2f", q.x or -1, q.y or -1)
            end
        end
        p("quests on map " .. m, list and (#ids > 0 and table.concat(ids, " ") or "empty") or "nil")
    end
    end, onError)
    if not ok then p("DEBUG FAILED", err) end
    self.db.debug = { when = date("%Y-%m-%d %H:%M:%S"), lines = lines }
    if noReload then return end
    if InCombatLockdown() then
        self:Print("report saved. Type /reload after combat to write it to disk.")
    else
        self:Print("report saved, reloading to write it to disk...")
        ReloadUI()
    end
end

---------------------------------------------------------------------------
-- Guide logic
---------------------------------------------------------------------------

-- Skipped steps are stored per character.
function WF:LoadChar()
    local id = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
    self.db.chars = self.db.chars or {}
    self.db.chars[id] = self.db.chars[id] or { manual = {} }
    self.manual = self.db.chars[id].manual
    self.char = self.db.chars[id]
end

function WF:AddGuide(g)
    table.insert(self.guides, g)
end

---------------------------------------------------------------------------
-- Quest facts (Data/Quests.lua): exact giver and turn-in positions, required
-- level, race and class limits, and prerequisites for every quest.
---------------------------------------------------------------------------

local RACE_BIT = { Human = 1, Orc = 2, Dwarf = 4, NightElf = 8, Scourge = 16, Tauren = 32, Gnome = 64, Troll = 128 }
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128,
    WARLOCK = 256, DRUID = 1024 }

local HOME_CONT = { Human = "EK", Dwarf = "EK", Gnome = "EK", Scourge = "EK", NightElf = "K", Orc = "K",
    Troll = "K", Tauren = "K" }

local function hasBit(mask, bit)
    return bit ~= nil and mask % (bit * 2) >= bit
end

local areaNames = {}
function WF:AreaZone(areaID)
    local name = areaNames[areaID]
    if name == nil then
        name = (C_Map.GetAreaInfo and try(C_Map.GetAreaInfo, areaID)) or false
        areaNames[areaID] = name
    end
    return name or nil
end

-- Is this quest offered to your race and class at all?
function WF:QuestFits(id)
    local d = id and self.Q and self.Q[id]
    if not d then return true end
    local _, race = UnitRace("player")
    local races, classes = d[4] or 0, d[5] or 0
    -- A race this table does not list is the Skyborne, whose bit depends on faction.
    local bit = RACE_BIT[race] or (UnitFactionGroup("player") == "Horde" and 2 ^ 33 or 2 ^ 32)
    if races > 0 and not hasBit(races, bit) then return false end
    if classes > 0 and CLASS_BIT[self.class] and not hasBit(classes, CLASS_BIT[self.class]) then return false end
    return true
end

-- Grey to you: too low to be worth picking up.
function WF:QuestGrey(id)
    local d = id and self.Q and self.Q[id]
    if not d or (d[2] or 0) <= 0 then return false end
    local range = (GetQuestGreenRange and try(GetQuestGreenRange)) or 8
    return d[2] + range < UnitLevel("player")
end

-- Generated chapters cover every zone, so they are stricter than grey: a
-- quest this far under your level is not worth the walk.
function WF:QuestStale(id)
    local d = id and self.Q and self.Q[id]
    if not d or (d[2] or 0) <= 0 then return false end
    return d[2] + 6 < UnitLevel("player")
end

-- Are the quests this one depends on finished?
function WF:PrereqsMet(id)
    local d = id and self.Q and self.Q[id]
    local pre = d and d[8]
    if not pre then return true end
    local anyOf, allOf = pre[1], pre[2]
    if anyOf and #anyOf > 0 then
        local ok = false
        for _, q in ipairs(anyOf) do
            if C_QuestLog.IsQuestFlaggedCompleted(q) then ok = true break end
        end
        if not ok then return false end
    end
    if allOf then
        for _, q in ipairs(allOf) do
            if not C_QuestLog.IsQuestFlaggedCompleted(q) then return false end
        end
    end
    return true
end

-- Fill a chapter's steps from the quest facts: quest name, required level,
-- and the exact position of the giver or turn-in NPC. A hand-written
-- position is replaced only when the data agrees with it to within 40 yards
-- (so it sharpens the spot without moving a step somewhere unexpected).
local function applyData(self, g)
    if g.dataApplied or not self.Q then return end
    g.dataApplied = true
    for i, step in ipairs(g.steps) do
        if g.gen then
            step.exact = step.q ~= nil
            if step.gate then g.gate = i end
            if step.run then g.runStep = i end
        end
        if step.az and not step.zone then step.zone = self:AreaZone(step.az) end
        local d = type(step.q) == "number" and self.Q[step.q]
        if d then
            step.name = step.name or d[1]
            step.qlevel = d[2]
            if step.t == "accept" and (d[3] or 0) > 1 then
                step.minLevel = math.max(step.minLevel or 0, d[3])
            end
            local loc = (step.t == "accept" and d[6]) or (step.t == "turnin" and d[7]) or nil
            local zone = loc and self:AreaZone(loc[1])
            if zone then
                if not step.x then
                    step.zone, step.x, step.y = zone, loc[2], loc[3]
                    step.npc = loc[4]
                elseif step.zone == zone then
                    local map = self:ZoneID(zone)
                    local c1, n1, w1 = self:ToWorld(map, step.x / 100, step.y / 100)
                    local c2, n2, w2 = self:ToWorld(map, loc[2] / 100, loc[3] / 100)
                    local near
                    if c1 and c2 then
                        near = math.sqrt((n1 - n2) ^ 2 + (w1 - w2) ^ 2) <= 40
                    else
                        near = math.abs(step.x - loc[2]) < 0.8 and math.abs(step.y - loc[3]) < 1.2
                    end
                    if near then
                        step.x, step.y, step.npc = loc[2], loc[3], loc[4]
                    end
                end
            end
        end
    end
end

-- Steps can vary by class: byClass = { SHAMAN = { text = ..., x = ..., y = ... } }
-- overrides fields for that class, and class = "WARRIOR" limits a step to one class.
local function applyClass(g, class)
    if g.classApplied then return end
    g.classApplied = true
    for _, step in ipairs(g.steps) do
        local over = step.byClass and step.byClass[class]
        if over then
            for k, v in pairs(over) do step[k] = v end
        elseif step.byClass then
            step.x, step.y = nil, nil -- no known location for this class yet
        end
    end
end

-- A character's route is a list of chapters: every guide that matches its
-- faction and race, in load order. The current chapter is the first one
-- with a step still to do.
function WF:PickGuide()
    local faction = UnitFactionGroup("player")
    local _, race = UnitRace("player")
    local _, class = UnitClass("player")
    self.class = class
    self.chapters = {}
    local raceKey = RACE_BIT[race] and race or "Skyborne"
    local pin = self.char and self.char.pin
    for _, g in ipairs(self.guides) do
        local raceOK = (not g.race and not g.races) or g.race == race or (g.races and g.races[race])
        -- A chapter written for one character only names it; a chapter far
        -- below your level is left out so old low-level quests don't appear.
        local charOK = not g.char or (g.char == (UnitName("player") or "") and self.db.personal ~= false)
        local lvl = UnitLevel("player")
        local levelOK = not g.levels or lvl <= g.levels[2] + 4
        if g.gen then
            raceOK = not g.races or g.races[raceKey]
            -- A zone chapter stays until you are past its level band. A
            -- dungeon stop appears once you are nearly in its range and goes
            -- when you are above it. Either stays while you still carry one
            -- of its quests, so nothing you picked up is left stranded.
            if g.dungeon then
                levelOK = lvl >= g.levels[1] - 1 and lvl <= g.levels[2]
            else
                levelOK = lvl <= g.levels[2] + 2
            end
            if not levelOK and g.faction == faction and raceOK then
                for _, st in ipairs(g.steps) do
                    if st.q and inLog(st.q) then levelOK = true break end
                end
            end
        end
        -- A chapter you chose in the settings is always in, whatever your level.
        g.pinned = pin ~= nil and g.key == pin
        if g.pinned then raceOK, levelOK = true, true end
        if g.faction == faction and raceOK and charOK and levelOK then
            applyClass(g, class)
            applyData(self, g)
            table.insert(self.chapters, g)
        end
    end
    -- Hand-written chapters first, in file order; generated ones after, in
    -- level order with your home continent first inside each level tier.
    local home = HOME_CONT[raceKey] or (faction == "Horde" and "K" or "EK")
    for i, g in ipairs(self.chapters) do g.seq = i end
    table.sort(self.chapters, function(a, b)
        if a.pinned ~= b.pinned then return a.pinned and true or false end
        local oa, ob = a.ord and a.ord[home] or 0, b.ord and b.ord[home] or 0
        if oa ~= ob then return oa < ob end
        return a.seq < b.seq
    end)
    return self.chapters[1]
end

-- Every chapter this character could be put on, in route order, for the
-- chapter picker. Includes ones the route has dropped as below your level.
function WF:AllChapters()
    local faction = UnitFactionGroup("player")
    local _, race = UnitRace("player")
    local raceKey = RACE_BIT[race] and race or "Skyborne"
    local home = HOME_CONT[raceKey] or (faction == "Horde" and "K" or "EK")
    local out = {}
    for i, g in ipairs(self.guides) do
        if g.faction == faction and (not g.char or g.char == (UnitName("player") or "")) then
            g.fileSeq = i
            out[#out + 1] = g
        end
    end
    table.sort(out, function(a, b)
        local oa, ob = a.ord and a.ord[home] or 0, b.ord and b.ord[home] or 0
        if oa ~= ob then return oa < ob end
        return a.fileSeq < b.fileSeq
    end)
    return out
end

-- Put yourself on a chapter of your choice (nil: back to the automatic route).
function WF:PinChapter(k)
    if not self.char then return end
    self.char.pin = k
    self.view = nil
    self:Reevaluate(true)
    if k then
        local g = self.chapters and self.chapters[1]
        if g and g.pinned then
            self:Print("You are on " .. (g.title or k) .. ". The automatic route picks up again when it is finished.")
        end
    else
        self:Print("Back on the automatic route.")
    end
end

local function key(g, i) return g.key .. ":" .. i end
local function questKey(step)
    return step.q or (step.key and ("k:" .. step.key)) or (step.name and ("n:" .. step.name))
end

function WF:IsDone(g, i)
    local step = g.steps[i]
    if self.manual[key(g, i)] then return true end
    if g.gen and g.gate then
        -- A dungeon stop. Its first step is the choice: Run it or Skip.
        local gk = key(g, g.gate)
        if i == g.gate then return self.manual[gk .. ":run"] or false end
        local carried = step.t == "turnin" and step.q and inLog(step.q) and ready(step.q)
        if self.manual[gk] and not carried then return true end -- passed on
        if step.after and not carried then return true end      -- shown under the run step, never alone
        -- The run is over: nothing left to pick up or prepare for it.
        if g.runStep and i < g.runStep and self.manual[key(g, g.runStep)] then return true end
    end
    -- A travel step that only matters while you carry a certain quest.
    if step.needq and not inLog(step.needq) then return true end
    if step.fp then return self.manual["fp:" .. step.fp] or self:TaxiKnown(step) end
    if step.inn then return self.manual["inn:" .. step.inn] or false end
    if step.class and step.class ~= self.class then return true end
    if step.skipClass and step.skipClass[self.class] then return true end
    local t = step.t
    if t == "accept" then
        local id = self:QID(step)
        if turnedIn(id) or inLog(id) then return true end
        -- Not for your race or class, or too low to matter: never pertinent.
        if not self:QuestFits(id) then return true end
        -- (Not on a chapter you chose yourself: there you want the low quests too.)
        if self.db.skipGrey ~= false and not g.pinned and (self:QuestGrey(id) or (g.gen and self:QuestStale(id))) then
            return true
        end
        -- Not offered yet at your level: come back to it later.
        return self:NotYet(g, i)
    elseif t == "turnin" or t == "do" then
        local id = self:QID(step)
        -- If you skipped picking the quest up, skip its later steps too.
        local k = questKey(step)
        if k and self.skippedQ and self.skippedQ[k] and not inLog(id) then return true end
        if g.gen or step.exact then
            -- Nothing to do for a quest you are not carrying.
            if turnedIn(id) or not inLog(id) then return true end
        end
        if t == "turnin" then return turnedIn(id) end
        if turnedIn(id) or ready(id) then return true end
        -- A step for one objective of the quest (one item to pick up).
        if step.obj or step.objText then return self:ObjectiveDone(id, step) end
        return false
    elseif t == "level" then
        return UnitLevel("player") >= (step.level or 1)
    end
    return false -- "goto" and "note" finish by arriving or by hand
end

-- True while a pickup should wait: you are under its required level, or
-- you stood at the NPC and it was not on offer (see WF:Defer).
function WF:NotYet(g, i)
    local st = g.steps[i]
    local lvl = UnitLevel("player")
    if st.minLevel and lvl < st.minLevel then return true end
    if g.gen and self:LogFull() then return true end
    -- An earlier quest it depends on is not finished yet.
    -- (Generated chapters only: hand-written ones were ordered and tested by hand.)
    if g.gen and type(st.q) == "number" and not self:PrereqsMet(st.q) then return true end
    local at = self.deferred and self.deferred[key(g, i)]
    return at ~= nil and lvl <= at
end

-- Called when you have stood at a quest giver for a while and the quest
-- never landed in your log: it probably needs a level or an earlier quest.
-- Set it aside until you next level up so the route can carry on.
function WF:Defer()
    local g, i, st = self.guide, self.stepIndex, self.step
    if not (g and i and st and st.t == "accept") or self.view then return end
    self.deferred = self.deferred or {}
    self.deferred[key(g, i)] = UnitLevel("player")
    -- Second time you have stood here with nothing on offer: the NPC or the
    -- quest is not there for you. Drop it for good rather than keep returning.
    local tries = self.char and self.char.tries
    if self.char and not tries then tries = {} self.char.tries = tries end
    local k = key(g, i)
    if tries then tries[k] = (tries[k] or 0) + 1 end
    if tries and tries[k] >= 2 then
        self.manual[k] = true
        self:Print((st.name or "That quest") .. " still isn't there. Dropped from your route (un-skip it in settings if it turns up).")
    else
        self:Print((st.name or "That quest") .. " isn't on offer yet. Moving on; I'll bring you back after your next level.")
    end
    self:Refresh()
end

function WF:Refresh()
    self.stepIndex, self.step = nil, nil
    self.skippedQ = {}
    local chapters = self.chapters or {}
    if not self.db.free then
        for _, g in ipairs(chapters) do
            self.guide = g
            for i = 1, #g.steps do
                local st = g.steps[i]
                if st.t == "accept" and (self.manual[key(g, i)] or self:NotYet(g, i)
                    or not self:QuestFits(st.q) or (self.db.skipGrey ~= false and not g.pinned and (self:QuestGrey(st.q)
                        or (g.gen and self:QuestStale(st.q))))) then
                    local k = questKey(st)
                    if k then self.skippedQ[k] = true end
                end
                if not self:IsDone(g, i) then
                    self.stepIndex, self.step = i, g.steps[i]
                    break
                end
            end
            if self.step then break end
        end
    end
    -- A chapter you chose is finished once nothing in it is left: let go of it.
    local first = chapters[1]
    if first and first.pinned and self.guide ~= first and not self.db.free and not self.unpinning then
        self.unpinning = true
        self:Print((first.title or "That chapter") .. " is finished. Back on the automatic route.")
        self.char.pin = nil
        self:Reevaluate(true)
        self.unpinning = nil
        return
    end
    -- Stop previewing once your real step moves on.
    if self.view and (self.lastIndex ~= self.stepIndex or self.view == self.stepIndex or self.db.free) then
        self.view = nil
    end
    self.lastIndex = self.stepIndex
    if self.UpdateText then self:UpdateText() end
    if self.RefreshOptions then self:RefreshOptions() end
end

-- "Loose ends": quests in your log that no chapter covers, where the game
-- or the quest facts place them in the zone you are standing in. They become
-- a short chapter of their own, done first, so jumping into a route part-way
-- never strands the quests you already carry.
function WF:BuildLooseEnds()
    local covered = {}
    for _, g in ipairs(self.chapters or {}) do
        if not g.loose then
            for _, st in ipairs(g.steps) do
                local id = self:QID(st)
                if id then covered[id] = true end
            end
        end
    end
    local zone = self:PlayerZonePos()
    local steps = {}
    local n = try(C_QuestLog.GetNumQuestLogEntries) or 0
    for i = 1, n do
        local info = C_QuestLog.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and not covered[id] then
            local d = self.Q and self.Q[id]
            local ender = d and d[7]
            local enderZone = ender and self:AreaZone(ender[1])
            local here = info.isOnMap or (enderZone ~= nil and enderZone == zone)
            if here then
                local name = info.title or (d and d[1]) or "Quest"
                steps[#steps + 1] = { t = "do", q = id, name = name, text = "Work on " .. name, area = "loose" }
                local turn = { t = "turnin", q = id, name = name,
                    text = "Hand in " .. name .. ((ender and ender[4] and ender[4] ~= "") and (" to " .. ender[4]) or "") }
                if enderZone then turn.zone, turn.x, turn.y = enderZone, ender[2], ender[3] end
                steps[#steps + 1] = turn
            end
        end
    end
    return steps
end

-- Work out afresh what is still worth doing, and say what changed.
function WF:Reevaluate(quiet)
    self.deferred = {}
    self.view = nil
    self.guide = self:PickGuide()
    -- Drop any earlier loose-ends chapter, then rebuild it.
    for i = #self.chapters, 1, -1 do
        if self.chapters[i].loose then table.remove(self.chapters, i) end
    end
    local loose = (self.db.looseEnds ~= false) and self:BuildLooseEnds() or {}
    if #loose > 0 then
        -- Normally first, so you clear what you carry before moving on. After a
        -- plan written for this one character, so it does not cut in front.
        local first = self.chapters[1]
        local at = (first and first.char) and (#self.chapters + 1) or ((first and first.pinned) and 2 or 1)
        table.insert(self.chapters, at, { key = "loose", loose = true, title = "Quests already in your log", steps = loose,
            faction = UnitFactionGroup("player") })
    end
    self:Refresh()
    local done, notYours, grey, waiting, open = 0, 0, 0, 0, 0
    for _, g in ipairs(self.chapters) do
        for i, st in ipairs(g.steps) do
            local id = self:QID(st)
            if st.t == "accept" and id and not self:QuestFits(id) then notYours = notYours + 1
            elseif st.t == "accept" and id and not turnedIn(id) and not inLog(id) and self:QuestGrey(id) then grey = grey + 1
            elseif st.t == "accept" and id and not turnedIn(id) and not inLog(id) and self:NotYet(g, i) then waiting = waiting + 1
            elseif self:IsDone(g, i) then done = done + 1
            else open = open + 1 end
        end
    end
    self.lastEval = string.format("%d steps still to do, %d already done, %d set aside until you level or finish an earlier quest, "
        .. "%d too low-level to bother with, %d not for your race or class, %d loose ends from your quest log",
        open, done, waiting, grey, notYours, #loose / 2)
    if not quiet then
        self:Print("Re-evaluated: " .. self.lastEval .. ".")
        if self.step then
            self:Print("You are on: " .. (self.step.text or self.step.name or "?") .. " (" .. (self.guide.title or "") .. ")")
        else
            self:Print("Nothing left in the written route for this character.")
        end
    end
end

-- The step on screen: the one you are previewing, or your current step.
function WF:Shown()
    local g = self.guide
    if self.view and g and g.steps[self.view] then return g.steps[self.view], self.view, true end
    return self.step, self.stepIndex, false
end

local function visible(self, step)
    if step.class and step.class ~= self.class then return false end
    if step.skipClass and step.skipClass[self.class] then return false end
    return true
end

function WF:StepVisible(step)
    return visible(self, step)
end

-- Look at the previous (-1) or next (+1) step without changing progress.
function WF:Browse(dir)
    if self.dng and self.DungeonMove then return self:DungeonMove(dir) end
    local g = self.guide
    if not g or self.db.free then return end
    local i = self.view or self.stepIndex or (#g.steps + 1)
    repeat i = i + dir until not g.steps[i] or visible(self, g.steps[i])
    if not g.steps[i] then return end
    self.view = (i ~= self.stepIndex) and i or nil
    if self.UpdateText then self:UpdateText() end
end

-- Other quests you can work on in the same area as the step on screen:
-- steps that share its "area" tag, are in your log and are not finished.
-- Returned as display text, one block per quest.
function WF:AlsoHereList()
    local s = self:Shown()
    local g = self.guide
    if not (s and g and s.area) then return nil end
    local seen, out = {}, {}
    local mainID = s.q and self:QID(s)
    if mainID then seen[mainID] = true end
    for i, st in ipairs(g.steps) do
        if st ~= s and st.area == s.area and st.t == "do" and visible(self, st) and not self.manual[key(g, i)] then
            local id = self:QID(st)
            if id and not seen[id] and inLog(id) and not ready(id) then
                seen[id] = true
                local lines = self:ObjectiveLines(id)
                if lines then out[#out + 1] = { index = i, name = st.name or "Quest", lines = lines } end
            end
        end
    end
    if #out == 0 then return nil end
    return out
end

function WF:AlsoHere()
    local list = self:AlsoHereList()
    if not list then return nil end
    local out = {}
    for _, e in ipairs(list) do out[#out + 1] = "|cffffd100" .. e.name .. "|r\n" .. e.lines end
    return table.concat(out, "\n")
end

-- Tick off any step of the current chapter by hand (used by clicking a
-- quest listed under "While you're here").
function WF:MarkStep(i)
    local g = self.guide
    if not (g and g.steps[i]) then return end
    self.manual[key(g, i)] = true
    self:Refresh()
end

-- A name for "this step of this chapter", for remembering what was ticked.
function WF:StepKey(i)
    return self.guide and i and key(self.guide, i) or nil
end

-- True if the guide knows where this quest is picked up ("accept") or
-- handed in ("turnin") and that place is not where you are standing. An NPC
-- offering it here should then be ignored by the automation.
function WF:Elsewhere(id, kind)
    if not id then return false end
    local pc, pn, pw = self:PlayerWorld()
    if not pc then return false end
    local known, here = false, false
    for _, g in ipairs(self.chapters or {}) do
        for _, st in ipairs(g.steps) do
            if st.t == kind and st.zone and st.x and self:QID(st) == id then
                local map = self:ZoneID(st.zone)
                local c, n, w = self:ToWorld(map, st.x / 100, st.y / 100)
                if c then
                    known = true
                    if c == pc and math.sqrt((n - pn) ^ 2 + (w - pw) ^ 2) <= 40 then here = true end
                end
            end
        end
    end
    return known and not here
end

function WF:TurnInElsewhere(id)
    return self:Elsewhere(id, "turnin")
end

function WF:IsSkipped(i)
    return self.guide and i and self.manual[key(self.guide, i)] or false
end

function WF:Skip()
    -- While previewing a step you skipped earlier, the button restores it.
    if self.view and self:IsSkipped(self.view) then
        self.manual[key(self.guide, self.view)] = nil
        self.view = nil
        self:Refresh()
        return
    end
    self.view = nil
    if self.guide and self.stepIndex then
        -- An inn or flight path skipped once stays skipped in every chapter.
        local st = self.step
        if st and st.fp then self.manual["fp:" .. st.fp] = true end
        if st and st.inn then self.manual["inn:" .. st.inn] = true end
        self.manual[key(self.guide, self.stepIndex)] = true
        self:Refresh()
    end
end

---------------------------------------------------------------------------
-- Inns and flight paths. The game only says which flight paths you know
-- while a flight map is open, so they are noted then and remembered.
---------------------------------------------------------------------------

local function stepWorld(self, st)
    local map = st.zone and st.x and self:ZoneID(st.zone)
    if not map then return nil end
    return self:ToWorld(map, st.x / 100, st.y / 100)
end

-- Do you already have the flight path this step is for?
function WF:TaxiKnown(st)
    local known = self.char and self.char.taxi
    if not known or #known == 0 then return false end
    local c, n, w = stepWorld(self, st)
    if not c then return false end
    for _, k in ipairs(known) do
        if k[1] == c and math.sqrt((k[2] - n) ^ 2 + (k[3] - w) ^ 2) <= 150 then return true end
    end
    return false
end

-- Mark the inn or flight path step you are standing at (in any chapter).
function WF:MarkService(field, range)
    local pc, pn, pw = self:PlayerWorld()
    if not pc then return end
    local hit = false
    for _, g in ipairs(self.chapters or {}) do
        for _, st in ipairs(g.steps) do
            if st[field] then
                local c, n, w = stepWorld(self, st)
                if c == pc and math.sqrt((n - pn) ^ 2 + (w - pw) ^ 2) <= range then
                    self.manual[(field == "fp" and "fp:" or "inn:") .. st[field]] = true
                    hit = true
                end
            end
        end
    end
    if hit then self:Refresh() end
end

-- A flight map is open: remember every flight path it shows as known.
function WF:ReadTaxiMap()
    self:MarkService("fp", 40)
    if not (self.char and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) then return end
    local map = (GetTaxiMapID and try(GetTaxiMapID)) or C_Map.GetBestMapForUnit("player")
    local nodes = map and try(C_TaxiMap.GetAllTaxiNodes, map)
    if type(nodes) ~= "table" then return end
    local unreachable = Enum and Enum.FlightPathState and Enum.FlightPathState.Unreachable or 2
    local list = self.char.taxi or {}
    for _, node in ipairs(nodes) do
        if node.state ~= unreachable and node.position then
            local x, y = node.position:GetXY()
            local c, n, w = self:ToWorld(map, x, y)
            if c then
                local have = false
                for _, k in ipairs(list) do
                    if k[1] == c and math.abs(k[2] - n) < 30 and math.abs(k[3] - w) < 30 then have = true break end
                end
                if not have then list[#list + 1] = { c, math.floor(n), math.floor(w) } end
            end
        end
    end
    self.char.taxi = list
    self:Refresh()
end

-- "Run it" on a dungeon stop: go on to its quest pick-ups.
function WF:RunDungeon()
    local g, i = self.guide, self.stepIndex
    if not (g and i and g.gate == i) or self.view then return end
    self.manual[key(g, i) .. ":run"] = true
    self:Refresh()
end

-- Is the quest log full? Then pick-ups wait until something is handed in.
function WF:LogFull()
    local _, n = try(C_QuestLog.GetNumQuestLogEntries)
    local max = try(C_QuestLog.GetMaxNumQuestsCanAccept) or 25
    return n ~= nil and n >= max
end

function WF:Near(dist)
    local s = self.step
    if self.view then return end
    if s and s.t == "goto" and dist < (s.r or 10) then self:Skip() end
end

-- Authoring aid: log your target (or your own spot) with a note.
function WF:Mark(note)
    local zone, x, y = self:PlayerZonePos()
    local line = string.format("M|%s|%s|%s|%.2f|%.2f|%s", UnitName("target") or "-", self.class or "?",
        zone or "?", x or 0, y or 0, note or "")
    table.insert(self.db.log, line)
    self:Print("marked: " .. line)
end

-- The route for the step on screen: any checkpoints still ahead (doorways,
-- tunnel mouths, path starts), then the destination. Each point is
-- { mapID, x, y } in 0-1 map units; checkpoints also carry via = their data.
-- Chains: checkpoints through buildings, caves and tunnels (see Nav.lua).
--   { id = "trollcave", zone = "Dun Morogh", nodes = { { x, y, r = 12 }, ... },
--     boxes = { { x1, y1, x2, y2 }, ... } (outline of a building's interior),
--     enter = "...", follow = "...", leave = "...", out = "..." }
-- A step whose target is inside one says inside = "<id>" (and at = <node>
-- for the node nearest the target, if not the last).
WF.chains = {}
function WF:AddChain(c)
    self.chains[c.id] = c
end

local function inBoxes(boxes, x, y)
    if not (boxes and x and y) then return false end
    for _, box in ipairs(boxes) do
        if x >= box[1] and x <= box[3] and y >= box[2] and y <= box[4] then return true end
    end
    return false
end

local function chainWorld(self, c)
    if c.w then return c.w end
    local map = self:ZoneID(c.zone)
    if not map then return nil end
    local w = {}
    for i, nd in ipairs(c.nodes) do
        local cc, n, ww = self:ToWorld(map, nd[1] / 100, nd[2] / 100)
        if not cc then return nil end
        w[i] = { n, ww }
    end
    c.w, c.map = w, map
    return w
end

local routeCache = {}
function WF:Route()
    local s = self:Shown()
    local now = GetTime()
    if self.viaStep ~= s then self.viaStep, self.viaIndex = s, 1 end
    local freeID = (not s) and self:FreeQuest() or nil
    if routeCache.s == s and routeCache.vi == self.viaIndex and routeCache.free == freeID
        and now - (routeCache.t or 0) < 0.5 then
        return routeCache.pts
    end
    local pts, final
    if s then
        local map = s.zone and self:ZoneID(s.zone)
        -- The data sometimes knows only one of a quest's objectives. When
        -- part of the quest is done but not all of it, the game's own marker
        -- for what is left beats the one fixed spot the step was written with.
        local fixed = map and s.x
        if fixed and self:Leftover(s) then
            local m, x, y = self:QuestPos(self:QID(s))
            if m then
                final = { m, x, y }
                fixed = false
            end
        end
        if final then
            -- taken from the game above
        elseif fixed then
            final = { map, s.x / 100, s.y / 100 }
        elseif s.q then
            local m, x, y = self:QuestPos(self:QID(s))
            if m then final = { m, x, y } end
        end
        if final then
            pts = {}
            if fixed then
                local zone, px, py = self:PlayerZonePos()
                local pc, pn, pw = self:PlayerWorld()
                if pc and zone == s.zone then
                    for id, ch in pairs(self.chains) do
                        local w = ch.zone == zone and chainWorld(self, ch)
                        if w then
                            local steps = self.Nav:ChainSteps(ch, w, pn, pw, s.inside == id, s.at,
                                inBoxes(ch.boxes, px, py))
                            for _, st in ipairs(steps) do
                                local nd = ch.nodes[st[1]]
                                pts[#pts + 1] = { ch.map, nd[1] / 100, nd[2] / 100,
                                    via = { auto = true, label = st[2] } }
                            end
                        end
                    end
                end
            end
            if s.via and map then
                for i = self.viaIndex, #s.via do
                    local v = s.via[i]
                    pts[#pts + 1] = { map, v[1] / 100, v[2] / 100, via = v }
                end
            end
            pts[#pts + 1] = final
        end
    else
        local m, x, y = self:QuestPos(freeID)
        if m then pts = { { m, x, y } } end
    end
    routeCache.s, routeCache.vi, routeCache.free, routeCache.t, routeCache.pts = s, self.viaIndex, freeID, now, pts
    return pts
end

-- The checkpoint you are currently heading for, if any.
function WF:CurrentVia()
    if self.navActive then return nil end -- following a learned path instead
    local pts = self:Route()
    return pts and pts[1] and pts[1].via or nil
end

function WF:NextVia()
    self.viaIndex = (self.viaIndex or 1) + 1
    routeCache.t = nil
    if self.UpdateText then self:UpdateText() end
end

-- What the arrow should point at: mapID, x, y (0-1), or nil.
-- True when a step given by exact quest ID still has work the step itself
-- does not describe: a hand-in whose quest is not finished, or a single
-- "do" step for a quest that has some objectives done and others open.
function WF:Leftover(s)
    local id = s and s.exact and s.q
    if not id or not inLog(id) or ready(id) then return false end
    if s.t == "turnin" then return true end
    if s.t ~= "do" or s.objText or s.obj then return false end
    local objs = try(C_QuestLog.GetQuestObjectives, id)
    if type(objs) ~= "table" or #objs < 2 then return false end
    for _, o in ipairs(objs) do
        if o.finished then return true end
    end
    return false
end

function WF:Target()
    local pts = self:Route()
    if not pts then return nil end
    local p = pts[1]
    return p[1], p[2], p[3]
end

-- Free mode: the quest you are tracking in the default UI. If the game has
-- no map marker for it (dungeon quests, for example), use the nearest quest
-- that does have one. Sets self.freeFallback to the tracked quest's ID then.
local free = {}
function WF:FreeQuest()
    local now = GetTime()
    if free.t and now - free.t < 1 then return free.id end
    local id = C_SuperTrack and try(C_SuperTrack.GetSuperTrackedQuestID)
    if not id or id == 0 then
        id = nil
        local n = try(C_QuestLog.GetNumQuestWatches) or 0
        if n > 0 then id = try(C_QuestLog.GetQuestIDForQuestWatchIndex, 1) end
    end
    self.freeFallback = nil
    if not id or not lookupQuestPos(id) then
        local near = nearestOnMap()
        if near then
            self.freeFallback = id
            id = near
        end
    end
    free.t, free.id = now, id
    return id
end

---------------------------------------------------------------------------
-- Events and slash commands
---------------------------------------------------------------------------

local ev = CreateFrame("Frame")
WF.ev = ev
local pending = false

local function queueRefresh()
    if pending then return end
    pending = true
    C_Timer.After(0.2, function()
        pending = false
        WF.safe(WF.Refresh)(WF)
    end)
end

ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:RegisterEvent("QUEST_ACCEPTED")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:RegisterEvent("QUEST_REMOVED")
ev:RegisterEvent("PLAYER_LEVEL_UP")
pcall(ev.RegisterEvent, ev, "PLAYER_XP_UPDATE")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
pcall(ev.RegisterEvent, ev, "SUPER_TRACKING_CHANGED")
pcall(ev.RegisterEvent, ev, "QUEST_WATCH_LIST_CHANGED")
pcall(ev.RegisterEvent, ev, "TAXIMAP_OPENED")
pcall(ev.RegisterEvent, ev, "ADDON_ACTION_BLOCKED")
pcall(ev.RegisterEvent, ev, "ADDON_ACTION_FORBIDDEN")
pcall(ev.RegisterEvent, ev, "HEARTHSTONE_BOUND")
pcall(ev.RegisterEvent, ev, "UI_INFO_MESSAGE")

ev:SetScript("OnEvent", WF.safe(function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        WayfarerDB = WayfarerDB or {}
        for k, v in pairs(defaults) do
            if WayfarerDB[k] == nil then WayfarerDB[k] = v end
        end
        WF.db = WayfarerDB
        -- Learned-path routing is experimental and off unless turned on again.
        if not WF.db.simplePathing then
            WF.db.pathing = false
            WF.db.simplePathing = true
        end
        -- One-time bump of the old 1-yard arrival distance.
        if not WF.db.arriveSet then
            WF.db.arrive = 3
            WF.db.arriveSet = true
        end
        WF.db.manual = nil
        WF:LoadChar()
        return
    end
    if not WF.db then return end
    if event == "PLAYER_ENTERING_WORLD" then
        WF:LoadChar()
        WF.guide = WF:PickGuide()
        C_Timer.After(3, function() WF.safe(WF.Reevaluate)(WF, true) end)
        if WF.BuildUI then WF:BuildUI() end
        if not WF.guide and not WF.greeted then
            WF.greeted = true
            WF:Print("no guide for this character yet, so the arrow follows your tracked quest. /wf for options.")
        end
    end
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        -- The game refused something an addon tried. Keep exactly what, so it
        -- can be fixed from the next debug report.
        local who, what = ...
        if who == ADDON and WF.db then
            WF.db.blocked = WF.db.blocked or {}
            local list = WF.db.blocked
            list[#list + 1] = date("%m-%d %H:%M:%S") .. " " .. event .. " " .. tostring(what) .. " combat=" ..
                tostring(InCombatLockdown and InCombatLockdown()) .. "\n" .. tostring(debugstack and debugstack(2, 12, 0) or "")
            while #list > 20 do table.remove(list, 1) end
        end
        return
    end
    if event == "TAXIMAP_OPENED" then WF:ReadTaxiMap() return end
    if event == "HEARTHSTONE_BOUND" then WF:MarkService("inn", 60) return end
    if event == "UI_INFO_MESSAGE" then
        local _, msg = ...
        if msg and msg == ERR_NEWTAXIPATH then WF:MarkService("fp", 60) end
        return
    end
    if event == "ZONE_CHANGED_NEW_AREA" then
        -- A new zone can bring different loose ends into play.
        C_Timer.After(2, function() WF.safe(WF.Reevaluate)(WF, true) end)
    end
    if WF.OnQuestEvent then WF:OnQuestEvent(event, ...) end
    queueRefresh()
end))

local function toggle(name, label)
    WF.db[name] = not WF.db[name]
    WF:Print(label .. (WF.db[name] and " on" or " off"))
    WF:Refresh()
end

SLASH_WAYFARER1, SLASH_WAYFARER2 = "/wf", "/wayfarer"
SlashCmdList.WAYFARER = WF.safe(function(msg)
    local raw = (msg or ""):match("^%s*(.-)%s*$")
    msg = raw:lower()
    if msg:sub(1, 4) == "mark" then
        WF:Mark(raw:sub(6))
        return
    end
    local yards = tonumber(msg:match("^arrive%s+([%d%.]+)$"))
    if yards then
        WF.db.arrive = yards
        WF.db.arriveSet = true
        WF:Print("arrival distance set to " .. yards .. " yd")
        return
    end
    if msg == "reeval" or msg == "re" or msg == "reevaluate" then
        WF:Reevaluate()
        return
    end
    if msg == "options" or msg == "config" or msg == "" then
        if WF.ToggleOptions then WF:ToggleOptions() end
        return
    end
    if msg == "auto" then toggle("auto", "Auto accept and turn in")
    elseif msg == "free" then toggle("free", "Free mode (follow tracked quest)")
    elseif msg == "line" then toggle("mapLine", "World map line")
    elseif msg == "mini" then toggle("miniLine", "Minimap trail")
    elseif msg == "path" then toggle("pathing", "Experimental learned-path routing")
    elseif msg == "record" then toggle("record", "Recorder")
    elseif msg == "lock" then toggle("locked", "Frame lock")
    elseif msg == "skip" then WF:Skip()
    elseif msg == "debug" then WF:Debug()
    elseif msg == "reset" then
        wipe(WF.manual)
        WF:Print("skipped steps cleared")
        WF:Refresh()
    elseif msg == "export" then
        if WF.ShowExport then WF:ShowExport() end
    elseif msg == "clearlog" then
        wipe(WF.db.log)
        WF:Print("recorder log cleared")
    elseif msg == "hide" or msg == "show" then
        if WF.frame then WF.frame:SetShown(msg == "show") end
    elseif msg == "help" then
        WF:Print("/wf opens the settings window. Commands: reeval, debug, mark <note>, arrive <yards>, auto, free, line, mini, path, record, lock, skip, reset, export, clearlog, show, hide")
    else
        WF:Print("unknown command. Try /wf")
    end
end)
