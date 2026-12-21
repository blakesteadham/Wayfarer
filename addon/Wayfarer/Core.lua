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
    hints = true,     -- plain instructions under each step
    groupQuests = false, -- "I have a group": elite quests are part of the route
    looseEnds = true, -- fold in quests from your log that the route does not cover
    record = true,    -- log where quests are accepted / turned in
    arrive = 3,       -- yards from the target before the arrow becomes the "here" marker
    locked = false,
    chars = {},       -- per-character state (steps skipped by hand)
    idFix = {},       -- guide quest ID -> ID the client actually uses
    log = {},         -- recorder output
}

WF.version = "0.36.0"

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

-- The list of zones is read from the world map tree. Where you stand must not
-- matter: at login the game does not yet know your map, and inside a dungeon
-- your map's tree holds no outdoor zones at all. So the fixed top-level maps
-- are tried as well, and a failed look-up is retried rather than remembered.
-- Order matters: the tree you are standing in and the two classic continents
-- come first and are never overridden. The world-level maps are only a last
-- resort for names not found yet, because this client also carries maps from
-- other versions of the game under the same zone names, and those do not
-- line up with the world you are in.
local ROOTS = { 1415, 1414, 947, 946 }
local zoneRank = {}
local function buildZoneIndex()
    local roots, seenRoot, found = { rootMap() }, {}, 0
    for _, r in ipairs(ROOTS) do roots[#roots + 1] = r end
    for rank, root in pairs(roots) do
        if root and not seenRoot[root] then
            seenRoot[root] = true
            local kids = try(C_Map.GetMapChildrenInfo, root, nil, true)
            if kids then
                for _, info in ipairs(kids) do
                    local name, id = info.name, info.mapID
                    if name and id then
                        local have = WF.zoneIDs[name]
                        -- Inside one tree a real zone (mapType 3) beats a
                        -- same-named cave or city; across trees the earlier one stays.
                        local better = not have or (zoneRank[name] == rank and info.mapType == 3)
                        -- It must be a map this world can place.
                        if better and try(C_Map.GetWorldPosFromMapPos, id, CreateVector2D(0.5, 0.5)) ~= nil then
                            WF.zoneIDs[name] = id
                            zoneRank[name] = zoneRank[name] or rank
                            found = found + 1
                        end
                    end
                end
            end
        end
    end
    return found
end

local triedZone, zoneMiss = {}, 0
function WF:ZoneID(name)
    if not name then return nil end
    -- Standing in it: the map the game has you on is the right one, whatever
    -- else in the map tree carries the same name (this client holds maps
    -- from other versions of the game: Mount Hyjal is one of them).
    local t = GetTime and GetTime() or 0
    if (self.hereAt or -100) + 2 <= t then
        self.hereAt = t
        local map, guard = C_Map.GetBestMapForUnit("player"), 0
        while map and map ~= 0 and guard < 6 do
            local info = C_Map.GetMapInfo(map)
            if not info then break end
            if info.mapType == 3 then
                if info.name and self.zoneIDs[info.name] ~= map
                    and try(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(0.5, 0.5)) ~= nil then
                    self.zoneIDs[info.name] = map
                    zoneRank[info.name] = 0
                    -- positions worked out through the other map are stale
                    if self.fm then
                        for _, list in pairs(self.fm) do
                            for _, m in ipairs(list) do if m.zone == info.name then m.c = nil end end
                        end
                    end
                end
                break
            end
            map = info.parentMapID
            guard = guard + 1
        end
    end
    local id = self.zoneIDs[name]
    if id then return id end
    local now = GetTime and GetTime() or 0
    if (triedZone[name] or -100) + 2 <= now then
        triedZone[name] = now
        buildZoneIndex()
        id = self.zoneIDs[name]
        if not id then zoneMiss = zoneMiss + 1 end
    end
    return id
end
function WF:ZoneMisses() return zoneMiss end

-- Returns continentID, north, west for a map position.
function WF:ToWorld(mapID, x, y)
    if not mapID or not x then return nil end
    local cont, pos = try(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if not pos then return nil end
    local a, b = pos:GetXY()
    return cont, a, b
end

-- Where you are in world terms: continent, north, west.
-- 1. The usual way, through the map you are on.
-- 2. Some places (Ironforge, in this client) have no map of their own for
--    the player. The game's raw position still works there; which of its two
--    numbers is north is learned out in the open, where both ways answer.
-- 3. Failing both, the middle of the zone you are in by name, flagged as
--    approximate: good enough to plan travel, not to steer an arrow.
function WF:PlayerWorld()
    self.posApprox = false
    local c, n, w
    local map = C_Map.GetBestMapForUnit("player")
    if map then
        local pos = C_Map.GetPlayerMapPosition(map, "player")
        if pos then
            local x, y = pos:GetXY()
            c, n, w = self:ToWorld(map, x, y)
        end
    end
    local a, b, _, inst = try(UnitPosition, "player")
    if type(a) ~= "number" or type(b) ~= "number" then a = nil end
    if c and a and inst == c and self.db then
        if math.abs(a - n) + math.abs(b - w) < 40 then self.db.upos = "nw"
        elseif math.abs(b - n) + math.abs(a - w) < 40 then self.db.upos = "wn" end
    end
    if c then return c, n, w end
    if IsInInstance and IsInInstance() then return nil end
    if a and inst then
        if self.db and self.db.upos == "wn" then return inst, b, a end
        return inst, a, b
    end
    local zone = GetRealZoneText and GetRealZoneText()
    local zmap = zone and zone ~= "" and self:ZoneID(zone)
    if zmap then
        c, n, w = self:ToWorld(zmap, 0.5, 0.5)
        if c then self.posApprox = true return c, n, w end
    end
    return nil
end

-- Your position on a given continent. A city or cave map can answer in its
-- own terms, which do not compare with a target out in the world; in that
-- case ask the maps above it (zone, then continent) instead.
function WF:PlayerWorldFor(cont)
    local c, n, w = self:PlayerWorld()
    if not cont or c == cont then return c, n, w end
    local map, guard = C_Map.GetBestMapForUnit("player"), 0
    while map and guard < 6 do
        local info = C_Map.GetMapInfo(map)
        map = info and info.parentMapID
        guard = guard + 1
        if map and map ~= 0 then
            local pos = try(C_Map.GetPlayerMapPosition, map, "player")
            if pos then
                local x, y = pos:GetXY()
                local c2, n2, w2 = self:ToWorld(map, x, y)
                if c2 == cont then return c2, n2, w2 end
            end
        end
    end
    return c, n, w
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
    -- One quest in several versions (a class or spec version each, as in the
    -- Tier 0.5 chain): whichever of them you hold or have handed in is it.
    if step.qs then
        for _, id in ipairs(step.qs) do
            if inLog(id) or turnedIn(id) then return id end
        end
    end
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

-- How many of an item you carry (bags only).
local function carried(itemID)
    local n
    if type(C_Item) == "table" and C_Item.GetItemCount then n = try(C_Item.GetItemCount, itemID) end
    if type(n) ~= "number" and type(GetItemCount) == "function" then n = try(GetItemCount, itemID) end
    return type(n) == "number" and n or nil
end

-- Plain instructions for a step, beyond its one-line title:
--   * what the quest asks, in the game's own words
--   * the item the quest handed you: that it is in your bags, or, if it is
--     not and the quest cannot be finished without it, how to get it back
-- Returns a list of lines (possibly empty). The second result is true when
-- one of them is a warning.
function WF:StepHints(s)
    local out, warn = {}, false
    if not s or self.db.hints == false then return out, warn end
    -- Written by hand for this step (hand-planned chapters): what the map
    -- cannot tell you, such as an elite to avoid or a potion to drink.
    if self.guide and self:EliteQuest(self.guide, s) then
        if s.t == "accept" then
            out[#out + 1] = "Elite quest: a group fight. Press Skip to pass on it."
        elseif s.t == "do" then
            out[#out + 1] = "Elite: a group fight. Press Skip to leave it for later."
        end
    end
    if s.tip then out[#out + 1] = s.tip end
    if not s.q then return out, warn end
    local q = self:QID(s)
    if not q then return out, warn end
    local t = s.t
    local have = inLog(q)
    local brief = self.Brief and self.Brief[q]
    if brief and (t == "do" or (t == "turnin" and have and not ready(q))) then
        out[#out + 1] = brief
    end
    -- A quest giver who walks about: the arrow knows only one spot on the path.
    local w = self.Wander and self.Wander[q]
    if w and t == "accept" and not have then out[#out + 1] = w end
    local p = self.Provided and self.Provided[q]
    if p and have and t ~= "accept" then
        local n = carried(p[1])
        if n == 0 and not ready(q) then
            -- Nothing done on the quest yet either: the item is simply gone.
            local progressed = false
            for _, o in ipairs(try(C_QuestLog.GetQuestObjectives, q) or {}) do
                if o.finished or (o.numFulfilled and o.numFulfilled > 0) then progressed = true break end
            end
            if not progressed then
                local fact = self.Q and self.Q[q]
                local giver = fact and fact[6] and fact[6][4]
                out[#out + 1] = "You don't have the " .. p[2] .. " this quest gives you. Abandon the quest and take it again"
                    .. (giver and (" from " .. giver) or "") .. " to get another."
                warn = true
            end
        elseif n and n > 0 then
            out[#out + 1] = (t == "turnin" and "Bring the " or "Use the ") .. p[2] .. " from your bags."
        end
    end
    return out, warn
end

-- Are all of a quest's objectives finished except the one named?
function WF:OthersDone(id, objText)
    local objs = id and try(C_QuestLog.GetQuestObjectives, id)
    if type(objs) ~= "table" or #objs == 0 then return false end
    for _, o in ipairs(objs) do
        if not (o.text and o.text:find(objText, 1, true)) and not o.finished then return false end
    end
    return true
end

-- Is the single objective a step points at finished? Matched by its text
-- when the client has it, otherwise by its position in the quest.
function WF:ObjectiveDone(id, step)
    local objs = id and try(C_QuestLog.GetQuestObjectives, id)
    if not objs then return false end
    if step.objText then
        -- "#2": the quest's second objective, for steps whose target has no
        -- name of its own to look for in the objective text.
        local k = tonumber(step.objText:match("^#(%d+)$"))
        if k then return objs[k] and objs[k].finished and true or false end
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
    -- While logging out the game has already let go of most of this: an
    -- empty picture must not replace a good one.
    if #log == 0 or snap.done == "" then return #log end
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
    p("zone look-ups that came back empty", self:ZoneMisses())
    p("flight paths remembered", self.char and self.char.taxi and #self.char.taxi or 0)
    for i, c in ipairs(self.db.clicks or {}) do
        if i > #self.db.clicks - 12 then p("click", c) end
    end
    p("blocked actions recorded", self.db.blocked and #self.db.blocked or 0)
    p("dungeon", self.dng and (self.dng.name .. " step " .. tostring(self.dngIndex)) or "none")
    p("dungeon log lines", self.db.dlog and #self.db.dlog or 0)
    for i, l in ipairs(self.db.dlog or {}) do
        if l:find("|map|", 1, true) or l:find("|pin|", 1, true) then p("dungeon map", l) end
    end
    p("race token", tostring((select(2, UnitRace("player")))) .. " / log full " .. tostring(self:LogFull()))
    p("walked-ground nodes on this continent", self.Nav:Count(cont))
    p("last path result", self.Nav.lastResult)
    p("path in use", self.navActive)
    local r = self:Route()
    local legs = {}
    for _, pt in ipairs(r or {}) do legs[#legs + 1] = pt.via and (pt.via.label or "checkpoint") or "target" end
    p("route", #legs > 0 and table.concat(legs, " > ") or "none")
    do
        local last = r and r[#r]
        local gc, gn, gw
        if last then gc, gn, gw = self:ToWorld(last[1], last[2], last[3]) end
        local c1, n1, w1 = self:PlayerWorld()
        local c2, n2, w2 = self:PlayerWorldFor(gc)
        p("arrow continents", "target " .. tostring(gc) .. " / you " .. tostring(c1) .. " / you via parent maps " .. tostring(c2)
            .. " / target map " .. tostring(last and last[1]))
        if gc and c2 == gc then p("distance to target", math.floor(math.sqrt((gn - n2) ^ 2 + (gw - w2) ^ 2)) .. " yd") end
        local list = self:Masters()
        local res, tot = 0, 0
        for _, m in ipairs(list or {}) do tot = tot + 1 if m.c then res = res + 1 end end
        p("flight masters placed on the map", res .. " of " .. tot)
        local tv = self.travel
        p("travel", tv and ((tv.src and (tv.src.name .. " -> " .. tv.land.name .. (tv.assume and " (assumed)" or "")) or "no flight")
            .. (tv.dock and (" | crossing " .. tv.dock[4] .. " -> " .. tv.lands[4]) or "")) or "none")
    end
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
    -- A chapter that was rebuilt has a new key (old skips must not land on
    -- different steps). The chapter you chose or were settled in follows it.
    for old, new in pairs(self.rekey or {}) do
        if self.char.pin == old then self.char.pin = new end
        if self.char.cur == old then self.char.cur = new end
    end
    -- Pick-ups set aside under the old rule (until your next level) stay set
    -- aside under the new one (until the NPC offers them).
    if self.char.deferred then
        self.char.notOffered = self.char.notOffered or {}
        for k in pairs(self.char.deferred) do self.char.notOffered[k] = true end
        self.char.deferred = nil
    end
end

function WF:Rekey(old, new)
    self.rekey = self.rekey or {}
    self.rekey[old] = new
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
                -- A zone you never started and have already outgrown is not
                -- worth the trip: the two extra levels are only for finishing
                -- a zone you are part-way through.
                if levelOK and lvl > g.levels[2] and g.faction == faction and raceOK then
                    local touched = false
                    for _, st in ipairs(g.steps) do
                        if st.q and (inLog(st.q) or turnedIn(st.q)) then touched = true break end
                    end
                    levelOK = touched
                end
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
        -- A chapter that is not part of leveling (the Tier 0.5 chain) is
        -- only ever on when you choose it in the chapter picker.
        if g.pinOnly and not g.pinned then levelOK = false end
        if g.faction == faction and raceOK and charOK and levelOK then
            applyClass(g, class)
            applyData(self, g)
            table.insert(self.chapters, g)
        end
    end
    -- Hand-written chapters first, in file order; generated ones after, in
    -- level order with your home continent first inside each level tier.
    local home = HOME_CONT[raceKey] or (faction == "Horde" and "K" or "EK")
    self.home = home
    for i, g in ipairs(self.chapters) do
        g.seq = i
        -- The level ladder in a chapter's name depends on which continent you started on.
        if g.titles and g.titles[home] then g.title = g.titles[home] end
    end
    table.sort(self.chapters, function(a, b)
        if a.pinned ~= b.pinned then return a.pinned and true or false end
        local oa, ob = self:EffOrd(a, home), self:EffOrd(b, home)
        if oa ~= ob then return oa < ob end
        return a.seq < b.seq
    end)
    return self.chapters[1]
end

-- A chapter's place in the route. A dungeon stop you reached before you were
-- high enough for it moves to just after the chapter you were on then (see
-- WF:NoteLateDungeons), so it comes up next instead of pulling you back.
function WF:EffOrd(g, home)
    home = home or self.home
    local o = g.ord and g.ord[home] or 0
    local late = g.dungeon and self.char and self.char.late and self.char.late[g.key]
    if late and late > o then return late end
    return o
end

-- Remember every dungeon stop the route has walked past while you were
-- still too low for it.
function WF:NoteLateDungeons()
    local cur = self.step and self.guide
    if not (cur and cur.gen and cur.ord and not cur.pinned and self.char and self.home) then return end
    local curOrd = self:EffOrd(cur)
    local lvl = UnitLevel("player")
    local faction = UnitFactionGroup("player")
    self.char.late = self.char.late or {}
    for _, g in ipairs(self.guides) do
        if g.gen and g.dungeon and g.faction == faction and g.levels and g.ord and lvl < g.levels[1] - 1
            and (g.ord[self.home] or 0) < curOrd and (self.char.late[g.key] or 0) < curOrd + 0.01 then
            self.char.late[g.key] = curOrd + 0.01
        end
    end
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
            if g.titles and g.titles[home] then g.title = g.titles[home] end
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
    -- Ticks left on a gathering loop (0.33 ticked each waypoint) mean nothing.
    if k and k:find("^FARM%-") and self.manual then
        local pre = k .. ":"
        for mk in pairs(self.manual) do
            if type(mk) == "string" and mk:sub(1, #pre) == pre then self.manual[mk] = nil end
        end
    end
    self.char.pin = k
    self.char.fwd = nil
    self.view = nil
    self:Reevaluate(true)
    if k then
        local g = self.chapters and self.chapters[1]
        if g and g.pinned and g.loop then
            self.loopSeg = nil
            self:Refresh()
            if self.UpdateText then self:UpdateText() end
            self:Print("You are on " .. (g.title or k) .. ". Follow the line on your minimap and map; it goes round and round. /wf farm off (or Automatic in the chapter picker) stops it.")
        elseif g and g.pinned then
            self:Print("You are on " .. (g.title or k) .. ". The automatic route picks up again when it is finished.")
        end
    else
        -- Start the automatic route from where the character really is.
        self.char.cur = nil
        self.adoptNow = true
        self:Refresh()
        if self.UpdateText then self:UpdateText() end
        self:Print("Back on the automatic route" .. (self.guide and self.guide.title and (": " .. self.guide.title) or "") .. ".")
    end
end

local function key(g, i) return g.key .. ":" .. i end
local function questKey(step)
    return step.q or (step.key and ("k:" .. step.key)) or (step.name and ("n:" .. step.name))
end

---------------------------------------------------------------------------
-- Elite quests
---------------------------------------------------------------------------
-- An elite quest is a group quest. The route leaves them alone unless you
-- tick "I have a group" in the settings: they are not picked up, and one
-- you carry anyway is never the step you are sent to (its hand-in comes
-- back when it is ready). Blake, solo at 56, was walked to Celastrus the
-- Bitter (57 elite) because only the pick-up carried the mark.
-- What counts as elite: a pick-up marked in a hand-planned chapter, the
-- list kept from public sources (Guides/Tuning.lua), and for a quest in
-- your log the game's own word for it.
function WF:AddElite(ids)
    self.eliteIDs = self.eliteIDs or {}
    for _, id in ipairs(ids) do self.eliteIDs[id] = true end
end

-- Quests an NPC on the route offers that the route leaves out, with the
-- reason. The automation does not take them (Auto.lua); the choice is yours.
function WF:AddLeave(list)
    self.leave = self.leave or {}
    for id, why in pairs(list) do self.leave[id] = why end
end

-- Quests that come in versions you choose between (a Tier 0.5 piece for
-- each spec): the route sends you there, but the automation never accepts
-- one for you, so you take the version you want.
function WF:AddChoose(ids, why)
    self.choose = self.choose or {}
    for _, id in ipairs(ids) do self.choose[id] = why or true end
end

local eliteTag = {}
function WF:GameElite(id)
    if type(id) ~= "number" or id == 0 then return false end
    local known = eliteTag[id]
    if known ~= nil then return known end
    local ok, elite = pcall(function()
        local tagID, tagName, flag
        if C_QuestLog and C_QuestLog.GetQuestTagInfo then
            local info = C_QuestLog.GetQuestTagInfo(id)
            if type(info) == "table" then tagID, tagName, flag = info.tagID, info.tagName, info.isElite
            elseif type(info) == "number" then tagID = info end
        end
        if tagID == nil and tagName == nil and GetQuestTagInfo then
            tagID, tagName = GetQuestTagInfo(id)
        end
        -- 1 is the Elite ("Group") tag; dungeon, raid and PvP quests have their own.
        return tagID == 1 or flag == true or tagName == "Elite" or tagName == "Group"
            or (type(ELITE) == "string" and tagName == ELITE)
    end)
    elite = ok and elite == true
    -- Only a quest in your log is sure to be known to the client.
    if elite or inLog(id) then eliteTag[id] = elite end
    return elite
end

-- Is this quest elite, as far as can be known before you have it?
function WF:EliteID(id)
    if type(id) ~= "number" or id == 0 then return false end
    if self.eliteIDs and self.eliteIDs[id] then return true end
    if self.eliteFlagFor ~= self.chapters then
        self.eliteFlag, self.eliteFlagFor = {}, self.chapters
        for _, g in ipairs(self.chapters or {}) do
            for _, st in ipairs(g.steps) do
                if st.elite and st.q then self.eliteFlag[self:QID(st) or st.q] = true end
            end
        end
    end
    if self.eliteFlag[id] then return true end
    return self:GameElite(id)
end

-- Is this step part of an elite quest? (Never inside a dungeon chapter:
-- everything there is group work and you chose to run it.)
function WF:EliteQuest(g, step)
    -- A chapter of group content you chose yourself (the Tier 0.5 chain):
    -- its elite parts are the point of it, not something to leave out.
    if not (g and step) or g.dungeon or g.group or step.dungeon then return false end
    if step.elite then return true end
    local q = step.q
    if not q then return false end
    if not g.eliteQ then
        g.eliteQ = {}
        for _, st in ipairs(g.steps) do
            if st.elite and st.q then g.eliteQ[st.q] = true end
        end
    end
    if g.eliteQ[q] then return true end
    local id = self:QID(step)
    if type(id) ~= "number" then return false end
    if self.eliteIDs and self.eliteIDs[id] then return true end
    return inLog(id) and self:GameElite(id) or false
end

-- Should the automation keep its hands off this quest when an NPC offers it?
function WF:LeaveElite(id)
    if self.guide and self.guide.group then return false end
    return not (self.db and self.db.groupQuests) and self:EliteID(id) or false
end

-- Say once per session which quests in your log the route is leaving alone
-- for being elite, so a quest the guide never mentions is not a mystery.
function WF:EliteNotice()
    if self.toldElite or not self.db or self.db.groupQuests then return end
    local names, seen = {}, {}
    for _, g in ipairs(self.chapters or {}) do
        if not g.dungeon then
            for _, st in ipairs(g.steps) do
                local id = st.t == "do" and not st.cut and self:QID(st)
                if type(id) == "number" and not seen[id] and inLog(id) and not ready(id) and self:EliteQuest(g, st) then
                    seen[id] = true
                    names[#names + 1] = (self.Q and self.Q[id] and self.Q[id][1]) or try(C_QuestLog.GetTitleForQuestID, id) or tostring(id)
                end
            end
        end
    end
    if #names == 0 then return end
    self.toldElite = true
    self:Print((#names == 1 and "An elite (group) quest in your log is left out of the route: "
        or "Elite (group) quests in your log are left out of the route: ") .. table.concat(names, ", ")
        .. ". Tick \"I have a group\" in /wf to bring " .. (#names == 1 and "it" or "them") .. " in.")
end

-- True for a step of an elite quest while the route is leaving those alone.
function WF:EliteWait(g, step)
    return not self.db.groupQuests and self:EliteQuest(g, step)
end

function WF:IsDone(g, i)
    local step = g.steps[i]
    -- A gathering loop never finishes: you stop it yourself (/wf farm off).
    if g.loop and step.t == "farm" then return false end
    if step.cut then return true end -- taken out of the route (Guides/Tuning.lua)
    if self.manual[key(g, i)] then return true end
    -- Profession chapters: a step that matters only until you hold or have
    -- handed in one of these quests (raising the skill for it, choosing a
    -- specialization at the trainer).
    if step.untilq then
        for _, id in ipairs(step.untilq) do
            if inLog(id) or turnedIn(id) then return true end
        end
    end
    if step.t == "skill" then
        return (self:SkillRank(step.skill) or 0) >= (step.rank or 1)
    end
    if step.t == "learn" then
        -- Done once you know the recipe(s), or once the quest they are for no
        -- longer needs them (you have the items some other way, or it is in).
        if self:KnowsRecipes(step.recipe) then return true end
        for _, id in ipairs(step.forq or {}) do
            if turnedIn(id) or (inLog(id) and ready(id)) then return true end
            if step.objText and inLog(id) and self:ObjectiveDone(id, step) then return true end
        end
        return false
    end
    -- Quests from your log that the route does not cover are offered only
    -- where you stand. They never send you to another zone, let alone
    -- across the sea (Blake: flown from Tanaris to Theramore for the boat to
    -- hand in an old class quest in Alterac, while the route wanted Tanaris).
    if g.loose then
        local zone = GetRealZoneText and GetRealZoneText() or ""
        if step.zone and zone ~= "" and step.zone ~= zone then return true end
    end
    -- A zone that is behind you: only what you still carry from it counts,
    -- and only while you happen to be in the zone where that step is. You
    -- are never sent back there for it.
    if g.gen and not g.dungeon and self:Behind(g) then
        local zone = GetRealZoneText and GetRealZoneText() or ""
        if not ((step.t == "turnin" or step.t == "do") and step.q and inLog(self:QID(step))
            and zone ~= "" and step.zone == zone) then
            return true
        end
    end
    if g.gen and g.gate then
        -- A dungeon stop. Its first step is the choice: Run it or Skip.
        local gk = key(g, g.gate)
        -- Already standing at the dungeon: you have made the choice, and
        -- pick-ups back in town are behind you. Go straight to what can be
        -- done here and the run itself. (Nothing is ticked off for good.)
        local here = self:AtDungeon(g)
        -- Already run (and not chosen again from settings): the question,
        -- the pick-ups and the run itself are over. What you still carry
        -- from it is handed in as after any run.
        if not g.pinned and not here and self:DungeonRan(g) and g.runStep and i <= g.runStep then return true end
        if i == g.gate and not self.manual[gk] and not here and not g.pinned and self:PastDungeon(g) then return true end
        if i == g.gate then return self.manual[gk .. ":run"] or here or false end
        if here and not self.manual[gk] and g.runStep and i < g.runStep and step.t == "accept" then return true end
        local carried = (step.t == "turnin" and step.q and inLog(step.q) and ready(step.q))
            or (step.post and step.q and inLog(step.q) and self:OthersDone(step.q, step.objText or ""))
        -- Passed on, or well past its level without having chosen to run
        -- it: the stop is over. A hand-in you still carry from it shows
        -- only while you are in the zone where it is handed in; it never
        -- pulls the route back to the dungeon.
        local over = self.manual[gk] or (not g.pinned and not self.manual[gk .. ":run"] and self:PastDungeon(g))
        if over then
            local zone = GetRealZoneText and GetRealZoneText() or ""
            if not (carried and zone ~= "" and step.zone == zone) then return true end
        end
        if step.after and not carried then return true end      -- shown under the run step, never alone
        -- The run is over: nothing left to pick up or prepare for it.
        if g.runStep and i < g.runStep and self.manual[key(g, g.runStep)] then return true end
    end
    -- A travel step that only matters while you carry a certain quest.
    if step.needq and not inLog(step.needq) then return true end
    -- The way in to a zone: pointless once you stand in it, or can fly in.
    if step.entry then
        local zone = GetRealZoneText and GetRealZoneText() or ""
        if zone ~= "" and zone == (step.entry.zone or self:AreaZone(step.entry.az)) then return true end
        for _, fp in ipairs(step.entry) do
            if not fp.zone then fp.zone = self:AreaZone(fp.az) end
            if self:TaxiKnown(fp) then return true end
        end
    end
    -- Elite quests are not picked up unless you have said you have a group.
    if step.t == "accept" and self:EliteWait(g, step) and not inLog(self:QID(step)) then return true end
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
        -- Work that can only be done inside a dungeon cannot be done from out
        -- here, and its hand-in is pointless until it is: step past both, so
        -- the quests you did finish can still be handed in. They come back
        -- the moment you are inside again.
        -- A last part done back outside (use what you found on someone): only
        -- once everything else in the quest is finished.
        if t == "do" and step.post and step.objText then
            if not inLog(id) or not self:OthersDone(id, step.objText) then return true end
            return self:ObjectiveDone(id, step)
        end
        -- An elite quest the route is leaving alone (no group): its hand-in
        -- waits until the quest is ready.
        if t == "turnin" and id and inLog(id) and not ready(id) and self:EliteWait(g, step) then return true end
        if not IsInInstance() then
            if t == "do" and step.dungeon then return true end
            if t == "turnin" and id and inLog(id) and not ready(id) then
                if not g.dungeonQ then
                    g.dungeonQ, g.postQ, g.doQ = {}, {}, {}
                    for _, st in ipairs(g.steps) do
                        if st.dungeon and st.q then g.dungeonQ[st.q] = true end
                        if st.post and st.q then g.postQ[st.q] = true end
                        if st.t == "do" and st.q and not st.cut and not st.opt then g.doQ[st.q] = true end
                    end
                end
                -- (unless what is left is a part done outside, which has its own step)
                if g.dungeonQ[step.q] and not g.postQ[step.q] then return true end
                -- A quest with work still to do and no step of its own in this
                -- chapter (a dungeon or battleground quest picked up in town):
                -- standing at the hand-in NPC will not finish it, so carry on
                -- with the route. The hand-in comes back once it is ready.
                if g.gen and not g.dungeon and not g.doQ[step.q] then
                    local objs = try(C_QuestLog.GetQuestObjectives, id)
                    if type(objs) == "table" and #objs > 0 then return true end
                end
                -- Its work was skipped by hand (a slow drop you gave up on):
                -- the hand-in steps aside with it, so one Skip is enough.
                -- It comes back by itself if the quest does get finished.
                if g.gen and not g.dungeon and g.doQ[step.q] then
                    local left = false
                    for j, st in ipairs(g.steps) do
                        if st.t == "do" and st.q == step.q and not st.cut and not st.opt and not self.manual[key(g, j)] then
                            left = true
                            break
                        end
                    end
                    if not left then
                        local objs = try(C_QuestLog.GetQuestObjectives, id)
                        if type(objs) == "table" and #objs > 0 then return true end
                    end
                end
            end
        end
        if t == "turnin" then return turnedIn(id) end
        if turnedIn(id) or ready(id) then return true end
        -- Work worth doing only while you are there anyway (a slow drop):
        -- listed under "While you're here", never the step you are sent to.
        -- The same for an elite quest while you have no group.
        if step.opt or self:EliteWait(g, step) then return true end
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
-- Quests whose NPCs are hostile until you stand well enough with a faction.
-- (strict: if this client cannot report reputation at all, hold them anyway.
-- For quests known not to be offered below the standing, where showing them
-- would send you to an NPC with nothing for you.)
function WF:AddRepQuests(faction, standing, name, ids, strict)
    self.repQ = self.repQ or {}
    for _, id in ipairs(ids) do self.repQ[id] = { faction, standing, name, strict } end
    self:WatchFaction(faction)
end

-- True when you stand at least that well with the faction (4 = Neutral).
-- If this client cannot say, nothing is held back.
function WF:RepOK(faction, standing, strict)
    local now = GetTime and GetTime() or 0
    self.repCache = self.repCache or {}
    local c = self.repCache[faction]
    if c and now - c.t < 5 then return c.v >= standing end
    local have
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local d = try(C_Reputation.GetFactionDataByID, faction)
        -- A faction you have never met is not in your list: for one that
        -- starts hostile, that means you are not there yet.
        have = type(d) == "table" and d.reaction or 0
    elseif GetFactionInfoByID then
        local _, _, st = try(GetFactionInfoByID, faction)
        have = st or 0
    else
        have = strict and 0 or 8
    end
    self.repCache[faction] = { t = now, v = have }
    return have >= standing
end

function WF:RepHeld(q)
    local r = self.repQ and q and self.repQ[q]
    return r and not self:RepOK(r[1], r[2], r[4]) and r or nil
end

function WF:NotYet(g, i)
    local st = g.steps[i]
    local lvl = UnitLevel("player")
    if type(st.q) == "number" and self:RepHeld(st.q) then return true end
    if st.minLevel and lvl < st.minLevel then return true end
    if g.gen and self:LogFull() then return true end
    -- An earlier quest it depends on is not finished yet.
    -- (Generated chapters only: hand-written ones were ordered and tested by hand.)
    if g.gen and type(st.q) == "number" and not self:PrereqsMet(st.q) then return true end
    -- Set aside because its NPC was not offering it (WF:SeeOffers, WF:Defer).
    -- Kept with the character. It is not come back for when you gain a
    -- level, as it once was: the route runs in order, so that would be a
    -- ride back to an earlier hub for a quest that may still not be there.
    -- It returns when the NPC is seen offering it, when your standing with a
    -- faction rises (WF:StandingCheck), or on Re-evaluate.
    local off = self.char and self.char.notOffered
    return off ~= nil and off[key(g, i)] == true
end

-- A zone chapter is behind you when you are a full level past where it was
-- meant to leave you (the level in its name). You are not sent back to one:
-- nothing new is picked up there, no inn or flight-path errands; only what
-- you still carry from it gets finished and handed in. A chapter you chose
-- yourself, or one you have settled into, is never behind.
function WF:Behind(g)
    if not g.gen or g.dungeon or g.pinned or g.loose then return false end
    if self.char and self.char.cur == g.key then return false end
    -- A hand-planned chapter says outright what levels it is for.
    if g.endLv == nil and g.hand and g.to then g.endLv = g.to end
    if g.endLv == nil then
        local t = (g.titles and self.home and g.titles[self.home]) or g.title or ""
        local b = t:match(": level [%d.]+ to ([%d.]+)$") or t:match(": level ([%d.]+), a short stop$") or t:match(": around level ([%d.]+)$")
        g.endLv = tonumber(b) or (t:find("side trip", 1, true) and g.levels and g.levels[2]) or false
    end
    return g.endLv and UnitLevel("player") >= g.endLv + 1 or false
end

-- Place names compared loosely: lower case, without a leading "The".
local function plain(s)
    s = (s or ""):lower():gsub("^the ", "")
    return s
end

-- Dungeons this character has run. Two kinds of evidence:
-- a boss kill seen inside the place (remembered from now on), or one of the
-- dungeon's own quests already handed in (which also covers runs made
-- before the addon kept track, and runs made without the guide).
function WF:NoteDungeonRun()
    if not self.char or not (IsInInstance and IsInInstance()) then return end
    local name = try(GetInstanceInfo)
    if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return end
    self.char.ran = self.char.ran or {}
    self.char.ran[plain(name)] = true
end

function WF:DungeonRan(g)
    local now = GetTime and GetTime() or 0
    if g.ranT and now - g.ranT < 3 then return g.ranV end
    local v = false
    local gate = g.gate and g.steps[g.gate]
    local name = gate and gate.name and plain(gate.name)
    local ran = self.char and self.char.ran
    if name and ran then
        for k in pairs(ran) do
            if k == name or k:find(name, 1, true) or name:find(k, 1, true) then v = true break end
        end
    end
    if not v then
        for _, st in ipairs(g.steps) do
            -- a hand-in that belongs to the run itself, not a pick-up errand
            if st.t == "turnin" and st.after and st.q and not st.cut and turnedIn(st.q) then v = true break end
        end
    end
    g.ranT, g.ranV = now, v
    return v
end

-- A dungeon stop is past once you are four levels over the level the route
-- meant you to run it at (the level in its name).
function WF:PastDungeon(g)
    if g.runLv == nil then
        local t = (g.titles and self.home and g.titles[self.home]) or g.title or ""
        g.runLv = tonumber(t:match("around level ([%d.]+)$")) or false
    end
    return g.runLv and UnitLevel("player") >= g.runLv + 4 or false
end

-- A chapter is ahead of you when the route means you to start it more than
-- a level above where you are (the first level in its name). Carrying a few
-- of its quests early is no reason to go there yet.
function WF:Ahead(g)
    if g.startLv == nil and g.hand and g.from then g.startLv = g.from end
    if g.startLv == nil then
        local t = (g.titles and self.home and g.titles[self.home]) or g.title or ""
        g.startLv = tonumber(t:match(": level ([%d.]+)")) or tonumber(t:match("around level ([%d.]+)$")) or false
    end
    return g.startLv and g.startLv > UnitLevel("player") + 1 or false
end

-- The zone chapter you are in the middle of, judged by your quest log: the
-- one you carry the most quests from (two at least). Zones behind you and
-- dungeon stops do not count.
function WF:ChapterInProgress()
    local best, bestN
    for _, g in ipairs(self.chapters or {}) do
        if g.gen and not g.dungeon and not g.loose and not self:Behind(g) and not self:Ahead(g) then
            local n, seen = 0, {}
            for _, st in ipairs(g.steps) do
                if st.q and not st.cut and not seen[st.q] and (st.t == "turnin" or st.t == "do") and inLog(self:QID(st)) then
                    seen[st.q] = true
                    n = n + 1
                end
            end
            if n >= 2 and (not bestN or n > bestN) then best, bestN = g, n end
        end
    end
    return best, bestN
end

-- You took a quest that belongs to another zone chapter in your route:
-- that is where you are questing now.
function WF:SettleByQuest(...)
    if not (self.char and self.chapters) or (self.chapters[1] and self.chapters[1].pinned) then return end
    local ids = {}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "number" then ids[v] = true end
    end
    for _, g in ipairs(self.chapters) do
        if g.gen and not g.dungeon and g ~= self.guide and not self:Ahead(g) and not self:Behind(g) then
            for _, st in ipairs(g.steps) do
                if st.t == "accept" and st.q and ids[st.q] and not st.cut and (self.Q == nil or self.Q[st.q]) then
                    self.char.cur = g.key
                    return
                end
            end
        end
    end
end

-- The zone a generated zone chapter belongs to, by the name the game uses.
local CITY_AREAS = { [1519] = true, [1537] = true, [1657] = true, [1637] = true, [1638] = true, [1497] = true }
function WF:ChapterZone(g)
    if g.zoneName == nil then
        local az = tonumber((g.key or ""):match("^G%-%a%-(%d+)%-"))
        -- Not the capitals: you log in there all the time without meaning
        -- to do the city's errands.
        if az and CITY_AREAS[az] then az = nil end
        g.zoneName = az and self:AreaZone(az) or false
    end
    return g.zoneName or nil
end

-- Are you at (or in) this chapter's dungeon? Judged by the place names the
-- game shows, which work in caves where it gives no map position.
function WF:AtDungeon(g)
    local gate = g.gate and g.steps[g.gate]
    local name = gate and gate.name and plain(gate.name)
    if not name or name == "" then return false end
    local now = GetTime and GetTime() or 0
    if g.atT and now - g.atT < 1 then return g.atV end
    local v = false
    for _, f in ipairs({ GetSubZoneText, GetMinimapZoneText, GetRealZoneText, GetZoneText }) do
        local z = f and plain(f())
        if z and z ~= "" and (z == name or z:find(name, 1, true)) then v = true break end
    end
    g.atT, g.atV = now, v
    return v
end

-- Called when you have stood at a quest giver for a while and the quest
-- never landed in your log: it is not there for you. Set it aside so the
-- route can carry on (see WF:NotYet for when it returns).
function WF:Defer()
    local g, i, st = self.guide, self.stepIndex, self.step
    if not (g and i and st and st.t == "accept") or self.view or not self.char then return end
    self.char.notOffered = self.char.notOffered or {}
    self.char.notOffered[key(g, i)] = true
    self:Print((st.name or "That quest") .. " isn't on offer. Set aside: it is picked up if it is offered on a later visit.")
    self:Refresh()
end

---------------------------------------------------------------------------
-- What a quest giver offers
---------------------------------------------------------------------------
-- The quest data does not know every condition a quest has, reputation
-- above all. The game does: a quest giver's window lists what it offers.
-- A pick-up the route expects from that NPC which is not in the list is not
-- there for you, so it is set aside on the spot, every pick-up of that NPC
-- at once, before the route ever asks for it. If the NPC offers it on a
-- later visit the mark comes off and the automation takes it.
-- Nothing is judged while the window also holds a quest ready to hand in:
-- handing in is what opens the next ones.
-- (Blake, 2026-12-05: sent to Elder Mistpaw for Shatter the Stonewatchers,
-- which the Barkskin only give at a higher standing than he had.)
function WF:SeeOffers(npc, offered, titles, handIn)
    if type(npc) ~= "string" or npc == "" or (issecretvalue and issecretvalue(npc)) then return end
    if IsInInstance() or not self.char or not self.db then return end
    -- Keep what was seen: it is the only record of what a standing unlocks.
    local seen = {}
    for id in pairs(offered) do seen[#seen + 1] = tostring(id) end
    table.sort(seen)
    self.db.offers = self.db.offers or {}
    local n = 0
    for _ in pairs(self.db.offers) do n = n + 1 end
    if n > 150 then self.db.offers = {} end
    self.db.offers[npc] = date("%m-%d %H:%M") .. " L" .. UnitLevel("player") .. " offers " .. (#seen > 0 and table.concat(seen, ",") or "nothing")
        .. (handIn and " (hand-in waiting)" or "") .. self:StandingNote()
    local g = self.guide
    if not g or g.dungeon then return end
    self.char.notOffered = self.char.notOffered or {}
    local set, changed, missing = self.char.notOffered, false, {}
    for i, st in ipairs(g.steps) do
        if st.t == "accept" and not st.cut then
            local id = self:QID(st)
            local d = type(id) == "number" and self.Q and self.Q[id]
            if d and d[6] and d[6][4] == npc then
                local k = key(g, i)
                if offered[id] or (d[1] and titles[d[1]]) then
                    if set[k] then set[k] = nil changed = true end
                elseif not handIn and not set[k] and not inLog(id) and not turnedIn(id) and not self.manual[k]
                    and not self:NotYet(g, i) and not self:IsDone(g, i) then
                    set[k] = true
                    changed = true
                    missing[#missing + 1] = d[1] or tostring(id)
                end
            end
        end
    end
    if #missing > 0 then
        self:Print(npc .. " is not offering " .. table.concat(missing, ", ") .. " yet. Set aside: the guide moves on, and "
            .. (#missing == 1 and "it is" or "they are") .. " picked up if offered on a later visit.")
    end
    if changed then self:Refresh() end
end

-- Your standing with the factions the route cares about, for the record.
function WF:StandingNote(brief)
    local out = ""
    for _, f in ipairs(self.repWatch or {}) do
        local reaction, value
        if C_Reputation and C_Reputation.GetFactionDataByID then
            local d = try(C_Reputation.GetFactionDataByID, f)
            if type(d) == "table" then reaction, value = d.reaction, d.currentStanding end
        elseif GetFactionInfoByID then
            local _, _, st, _, _, v = try(GetFactionInfoByID, f)
            reaction, value = st, v
        end
        -- (brief: the standing only; the points move with every kill)
        out = out .. " | faction " .. f .. " standing " .. tostring(reaction) .. (brief and "" or (" at " .. tostring(value)))
    end
    return out
end

function WF:WatchFaction(id)
    self.repWatch = self.repWatch or {}
    for _, f in ipairs(self.repWatch) do if f == id then return end end
    self.repWatch[#self.repWatch + 1] = id
end

-- A higher standing with a faction is what opens reputation quests. When
-- one rises a step (Unfriendly to Neutral, say), everything set aside as
-- "not offered" is looked at again: the route goes back to those NPCs.
function WF:StandingCheck()
    if not self.char then return end
    local now = {}
    for _, f in ipairs(self.repWatch or {}) do
        local reaction
        if C_Reputation and C_Reputation.GetFactionDataByID then
            local d = try(C_Reputation.GetFactionDataByID, f)
            reaction = type(d) == "table" and d.reaction or nil
        elseif GetFactionInfoByID then
            local _, _, st = try(GetFactionInfoByID, f)
            reaction = st
        end
        if type(reaction) == "number" then now[f] = reaction end
    end
    local was, rose = self.standing or {}, false
    for f, r in pairs(now) do
        if was[f] and r > was[f] then rose = true end
    end
    self.standing = now
    if rose and self.char.notOffered and next(self.char.notOffered) then
        self.char.notOffered = nil
        self:Print("Your standing with a faction rose: looking again at the quests that were not on offer.")
        self:Refresh()
    end
end

function WF:Refresh()
    self.stepIndex, self.step = nil, nil
    self.skippedQ = {}
    local chapters = self.chapters or {}
    if not self.db.free then
        local function find(order)
            self.stepIndex, self.step = nil, nil
            self.skippedQ = {}
            for _, g in ipairs(order) do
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
                -- Inside a chapter the route is strictly in order: the first step
                -- not yet done, wherever you happen to be standing. (Blake,
                -- 2026-12-05: "a linear guide where it just guides me through
                -- regardless of where i am". Two rules used to jump the queue,
                -- a pick-up or hand-in within 150 yards and a ready hand-in in
                -- the zone you stood in; the first one walked him, Hostile,
                -- into Barkskin Burrow ahead of the quest that makes its
                -- furbolgs stop attacking.) Where you stand still decides
                -- which chapter you are in, further down.
                if self.step then return g end
            end
        end
        local function front(g)
            if not g or chapters[1] == g then return chapters end
            local order = { g }
            for _, x in ipairs(chapters) do if x ~= g then order[#order + 1] = x end end
            return order
        end
        local pinned = chapters[1] and chapters[1].pinned
        local byKey = {}
        for _, g in ipairs(chapters) do byKey[g.key] = g end

        -- 1. Standing at a dungeon whose stop is somewhere in your route: that
        --    stop is what you are doing now, whatever chapter was next in line.
        local here
        if not pinned then
            for _, g in ipairs(chapters) do
                if g.gen and g.dungeon and g.gate and not self.manual[key(g, g.gate)] and self:AtDungeon(g) then here = g break end
            end
        end
        self.hereKey = here and here.key or nil

        -- 2. Otherwise the chapter you last settled into (see 3), while it
        --    still has something for you.
        local cur = not pinned and not here and self.char and self.char.cur and byKey[self.char.cur] or nil
        local got = find(front(here or cur))
        if cur and got ~= cur then
            -- nothing left in it: back to the route's own order
            self.char.cur = nil
            self.char.fwd = nil
            cur = nil
        end

        -- 3. Where you are counts. When you log in, come out of a dungeon or
        --    press "Re-evaluate": if the step the route wants is in some
        --    other zone, but the zone you are standing in has a chapter with
        --    work you can do at your level, settle into that one. Finish
        --    where you are, then move on. Quests you have already done are
        --    not counted as work, so a zone you cleared before is left alone.
        --    It is not checked on every zone line you cross, or riding
        --    through a zone would drag the route there. Picking up a quest
        --    somewhere settles you there too (WF:SettleByQuest).
        local zone = GetRealZoneText and GetRealZoneText() or ""
        local flying = UnitOnTaxi and UnitOnTaxi("player")
        local look = self.adoptNow and zone ~= "" and not flying
        if look then self.adoptNow = nil end
        -- A chapter you moved on to after finishing the one you chose
        -- stays put until it runs out: a couple of old quests in your log
        -- from somewhere else do not pull the route back there.
        local onward = cur and self.char and self.char.fwd == cur.key
        if onward then look = false end
        local mid = look and not pinned and not here and self.char and self:ChapterInProgress()
        if mid then
            -- What you are in the middle of comes first: your quest log says
            -- which zone you are working on, wherever you happen to stand.
            self.char.cur = mid.key
            self.skippedQ = {}
            if find(front(mid)) ~= mid then
                self.char.cur = nil
                find(front(here or cur))
            end
        elseif look and not pinned and not here
            and self.step and ((self.step.zone and self.step.zone ~= zone) or self.step.gate) and self.char then
            local lvl = UnitLevel("player")
            local before, beforeI, beforeG = self.step, self.stepIndex, self.guide
            local pick
            for _, g in ipairs(chapters) do
                if g.gen and not g.dungeon and g ~= got and g.levels and g.levels[1] <= lvl + 1 and not self:Behind(g) and not self:Ahead(g) and self:ChapterZone(g) == zone then
                    -- its next step must itself be here, not an errand elsewhere
                    if find({ g }) == g and self.step.zone == zone then pick = g break end
                end
            end
            if pick then
                self.char.cur = pick.key
                find(front(pick))
            else
                self.skippedQ = {}
                find(front(here or cur))
            end
        end
        self:NoteLateDungeons()
    end
    -- A chapter you chose is finished once nothing in it is left: let go of it.
    local first = chapters[1]
    if first and first.pinned and not first.loop and self.guide ~= first and not self.db.free and not self.unpinning then
        self.unpinning = true
        self.char.pin = nil
        -- Carry on from where the character really is (quest log first,
        -- then the zone you stand in), not from the earliest chapter that
        -- still has something in it.
        self.char.cur = nil
        self.char.fwd = nil
        self.adoptNow = true
        self:Reevaluate(true)
        -- Then forwards: the chapter that follows the one you chose in the
        -- route, if it has something for you now, rather than an earlier
        -- one with a few leftovers (finish Winterspring, go on to Hyjal).
        local list, at = self.chapters or {}, nil
        for i, g in ipairs(list) do if g == first then at = i break end end
        for i = (at or #list) + 1, #list do
            local g = list[i]
            if g.gen and not g.loose and not self:Behind(g) and not self:Ahead(g) then
                local has = false
                for j = 1, #g.steps do
                    if not self:IsDone(g, j) then has = true break end
                end
                if has then
                    self.char.cur = g.key
                    self.char.fwd = g.key
                    self.adoptNow = nil
                    self:Refresh()
                    break
                end
            end
        end
        self.unpinning = nil
        local name = first.questName or (first.title or "That chapter"):gsub(":.*$", "")
        self:Print(name .. " is finished: nothing is left in it for this character. Next: "
            .. ((self.guide and self.guide ~= first and self.guide.title) or "the automatic route") .. ".")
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
    if not quiet then self.adoptNow = true end
    -- Only pressing Re-evaluate yourself gives set-aside pick-ups another try.
    if not quiet and self.char then self.char.notOffered = nil end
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
            if st.cut then -- not part of the route
            elseif st.t == "accept" and id and not self:QuestFits(id) then notYours = notYours + 1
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
    if step.cut then return false end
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
                if lines then
                    local name = st.name or "Quest"
                    if self:EliteQuest(g, st) then name = name .. " |cffff7060(elite, for a group)|r" end
                    out[#out + 1] = { index = i, name = name, lines = lines }
                end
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

-- Which step of the current chapter is about this objective line? A quest
-- with several parts has one step per part, each naming its objective.
function WF:ObjectiveStep(line)
    local s, g = self:Shown(), self.guide
    if not (s and g and s.q and line) then return nil end
    for i, st in ipairs(g.steps) do
        if st.q == s.q and st.t == "do" and st.objText and line:find(st.objText, 1, true) then return i end
    end
    return nil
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
            -- (Not a step whose spot is only the way in: the NPC is inside.)
            if st.t == kind and st.zone and st.x and not st.indoors and self:QID(st) == id then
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
    if self.guide and self.guide.loop and self.step and self.step.t == "farm" then
        self:Print("The mining loop goes round as long as you like. To stop it: /wf farm off (or Automatic route in the settings).")
        return
    end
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

-- Gathering loops (Guides/Farm.lua): one closed line round a zone, the way
-- Zygor's gathering routes work. You follow the line; the arrow aims a
-- little way ahead of where you are on it, so there is no spot to reach and
-- nothing to tick off. g.path = { x1, y1, x2, y2, ... } in map percent.
local LOOP_LEAD = 45 -- yards ahead along the line that the arrow aims at

function WF:LoopData(g)
    if not (g and g.loop and g.path) then return nil end
    if g.loopW then return g.loopW end
    local s = g.steps[1]
    local map = s and s.zone and self:ZoneID(s.zone)
    local p = g.path
    if not map or #p < 6 then return nil end
    local w = { map = map }
    for i = 1, #p - 1, 2 do
        local c, n, west = self:ToWorld(map, p[i] / 100, p[i + 1] / 100)
        if not c then return nil end
        w.c = c
        w[#w + 1] = { n, west, x = p[i], y = p[i + 1] }
    end
    local total = 0
    for i = 1, #w do
        local a, b = w[i], w[i % #w + 1]
        a.len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
        a.s = total
        total = total + a.len
    end
    w.total = total
    g.loopW = w
    return w
end

local function loopProject(w, i, pn, pw)
    local a, b = w[i], w[i % #w + 1]
    local dn, dw = b[1] - a[1], b[2] - a[2]
    local len2 = dn * dn + dw * dw
    local t = len2 > 0 and ((pn - a[1]) * dn + (pw - a[2]) * dw) / len2 or 0
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    return t, math.sqrt((a[1] + dn * t - pn) ^ 2 + (a[2] + dw * t - pw) ^ 2)
end

-- Where you are on the loop and where the arrow should aim: map, x, y (0-1)
-- of the point LOOP_LEAD yards ahead of you along the line. Nil when you are
-- not on the loop's continent (then the step's own spot is the goal).
function WF:LoopTrack(g)
    local w = self:LoopData(g)
    if not w then return nil end
    local pc, pn, pw = self:PlayerWorldFor(w.c)
    if not pc or pc ~= w.c then return nil end
    local n = #w
    local bi, bt, bd
    -- Carry on from the stretch you were on, so a nearby stretch of the
    -- loop (or a crossing) does not make you jump while you mine a vein a
    -- little off the line.
    -- Only the stretch around where you were counts (up to 80 yd on along
    -- the line, 150 yd back): stepping off the line to mine a vein must not
    -- hop you onto another part of the loop that happens to pass nearby,
    -- and coming back to the line puts you back where you left it.
    -- Where the line goes up a dead-end valley and comes back the same way,
    -- the way in and the way out lie on top of each other: of the stretches
    -- (nearly) as close as the closest, the one that moves you on least is
    -- taken, so you go to the end and then back; going back along the line
    -- needs a stretch behind you that is clearly (12 yd) closer.
    local last = self.loopSeg and self.loopSeg.key == g.key and self.loopSeg.i
    if last then
        local at0 = self.loopSeg.at or w[last].s
        local total, half = w.total, w.total / 2
        local fi, ft, fd, fa, ri, rt, rd
        local function consider(i)
            local t, d = loopProject(w, i, pn, pw)
            local adv = (w[i].s + t * w[i].len - at0 + half) % total - half
            if adv >= -2 then
                if not fd or d < fd - 3 or (d <= fd + 3 and adv < fa) then fi, ft, fd, fa = i, t, d, adv end
            elseif not rd or d < rd then
                ri, rt, rd = i, t, d
            end
        end
        local i, guard = last, 0
        while guard < n do
            local ahead = (w[i].s - at0) % total
            if guard > 0 and ahead > 80 and ahead < total - 30 then break end
            consider(i)
            i = i % n + 1
            guard = guard + 1
        end
        i, guard = (last - 2) % n + 1, 0
        while guard < n do
            local behind = (at0 - w[i].s - w[i].len) % total
            if behind > 150 and behind < total - 80 then break end
            consider(i)
            i = (i - 2) % n + 1
            guard = guard + 1
        end
        if rd and (not fd or rd < fd - 12) then
            bi, bt, bd = ri, rt, rd
        elseif fd then
            bi, bt, bd = fi, ft, fd
        end
    end
    -- Well away from the stretch you were on: if you are on the line
    -- somewhere else (or far from all of it), that is where you are now.
    local full = false
    if not bd or bd > 20 then
        local fi, ft, fd
        for i = 1, n do
            local t, d = loopProject(w, i, pn, pw)
            if not fd or d < fd then fi, ft, fd = i, t, d end
        end
        if not bd or bd > 120 or (fd <= 12 and fd < bd - 8) then
            bi, bt, bd, full = fi, ft, fd, true
        end
    end
    local at = w[bi].s + bt * w[bi].len
    -- Off the line, mining a vein to the side, where you are on the loop
    -- stays put: going back is believed only once you are on the line again
    -- (within 12 yd), going on only while you are walking alongside it
    -- (within 40 yd, and no more than 60 yd on at once, so you cannot skip
    -- the end of a dead-end valley by cutting across). Meanwhile the arrow
    -- leads on from where you left the line.
    local anchor = last and self.loopSeg
    local adv = anchor and (at - anchor.at) % w.total
    if full or not anchor or bd <= 12 or (bd <= 40 and adv <= 60) then
        self.loopSeg = { key = g.key, i = bi, at = at }
    else
        bi, at = anchor.i, anchor.at
        bt = w[bi].len > 0 and math.max(0, math.min(1, (at - w[bi].s) % w.total / w[bi].len)) or 0
    end
    self.loopInfo = { key = g.key, off = bd, at = at, frac = w.total > 0 and at / w.total or 0 }
    -- walk LOOP_LEAD yards on along the line
    local i, along, guard = bi, bt * w[bi].len + LOOP_LEAD, 0
    while along > w[i].len and guard < n do
        along = along - w[i].len
        i = i % n + 1
        guard = guard + 1
    end
    local a, b = w[i], w[i % n + 1]
    local f = a.len > 0 and math.min(along / a.len, 1) or 0
    return w.map, (a.x + (b.x - a.x) * f) / 100, (a.y + (b.y - a.y) * f) / 100
end

-- The loop as minimap dots every few yards, in world yards, each with how
-- far along the loop it is (s).
function WF:LoopDots(g)
    local w = self:LoopData(g)
    if not w then return nil end
    if g.loopDots then return g.loopDots end
    local dots = { loop = true, i = 1, total = w.total, key = g.key }
    for k = 1, #w do
        local a, b = w[k], w[k % #w + 1]
        local steps = math.max(1, math.floor(a.len / 6))
        for j = 0, steps - 1 do
            local f = j / steps
            dots[#dots + 1] = { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, s = a.s + a.len * f }
        end
    end
    g.loopDots = dots
    return dots
end

---------------------------------------------------------------------------
-- Profession quests (Guides/Professions.lua): chapters you choose
-- (/wf prof, or the chapter picker), with two kinds of step of their own:
-- reach a skill rank ("skill"), and learn a recipe ("learn"). Your skills
-- come from the game; the recipes you know are noted when you learn one and
-- whenever you open the profession window.
---------------------------------------------------------------------------
local PROF_NAME = { [164] = "Blacksmithing", [165] = "Leatherworking", [202] = "Engineering", [171] = "Alchemy",
    [197] = "Tailoring", [333] = "Enchanting", [185] = "Cooking", [129] = "First Aid", [356] = "Fishing",
    [186] = "Mining", [182] = "Herbalism", [393] = "Skinning" }
WF.PROF_NAME = PROF_NAME

-- { [skill line] = rank } for everything this character has trained.
function WF:SkillRanks()
    local now = GetTime and GetTime() or 0
    local c = self.skillCache
    if c and now - c.t < 3 then return c.r end
    local r = {}
    if GetProfessions and GetProfessionInfo then
        for _, idx in pairs({ try(GetProfessions) }) do
            if idx then
                local name, _, rank, _, _, _, line = try(GetProfessionInfo, idx)
                if line then r[line] = rank or 0 end
                for id, n in pairs(PROF_NAME) do
                    if n == name and not r[id] then r[id] = rank or 0 end
                end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, (try(GetNumSkillLines) or 0) do
            local name, header, _, rank = try(GetSkillLineInfo, i)
            if name and not header then
                for id, n in pairs(PROF_NAME) do
                    if n == name and not r[id] then r[id] = rank or 0 end
                end
            end
        end
    end
    self.skillCache = { t = now, r = r }
    return r
end

function WF:SkillRank(id)
    return id and self:SkillRanks()[id]
end

-- Recipes this character knows, by name (lower case).
function WF:NoteRecipe(name)
    if not (name and self.char) then return end
    self.char.recipes = self.char.recipes or {}
    self.char.recipes[name:lower()] = true
end

function WF:KnowsRecipes(want)
    if not want then return false end
    local known = self.char and self.char.recipes or {}
    if type(want) == "string" then return known[want:lower()] or false end
    for _, n in ipairs(want) do
        if not known[n:lower()] then return false end
    end
    return #want > 0
end

-- Read every recipe in the open profession window.
function WF:ReadRecipes()
    if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeInfo then
        for _, id in ipairs(try(C_TradeSkillUI.GetAllRecipeIDs) or {}) do
            local info = try(C_TradeSkillUI.GetRecipeInfo, id)
            if type(info) == "table" and info.name and info.learned ~= false then self:NoteRecipe(info.name) end
        end
    end
    if GetNumTradeSkills and GetTradeSkillInfo then
        for i = 1, (try(GetNumTradeSkills) or 0) do
            local name, kind = try(GetTradeSkillInfo, i)
            if name and kind ~= "header" then self:NoteRecipe(name) end
        end
    end
end

-- "You have learned how to create a new item: X."
function WF:RecipeMessage(msg)
    local pat = ERR_LEARN_RECIPE_S
    if not (msg and pat) then return end
    pat = "^" .. pat:gsub("([%(%)%.%-%+%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
    local name = msg:match(pat)
    if name then
        self:NoteRecipe(name)
        if self.Refresh then self:Refresh() end
        if self.UpdateText then self:UpdateText() end
    end
end

-- Profession chapters for your faction, with whether you have the profession.
function WF:ProfList()
    local out, ranks = {}, self:SkillRanks()
    for _, g in ipairs(self.guides or {}) do
        if g.prof and g.faction == UnitFactionGroup("player") then
            out[#out + 1] = { g = g, have = ranks[g.profSkill] ~= nil }
        end
    end
    return out
end

-- A quest in your log that one of these chapters covers, while you are not
-- on it: say once a session that the chapter is there.
function WF:ProfHint(onlyID)
    if not self.char then return end
    self.profHinted = self.profHinted or {}
    local cur = self.chapters and self.chapters[1]
    for _, e in ipairs(self:ProfList()) do
        local g = e.g
        if not self.profHinted[g.key] and not (cur == g and g.pinned) then
            for _, st in ipairs(g.steps) do
                local ids = st.qs or (st.q and { st.q }) or {}
                for _, id in ipairs(ids) do
                    if (not onlyID or onlyID == id) and inLog(id) then
                        self.profHinted[g.key] = true
                        self:Print("There is a step-by-step chapter for " .. (g.questName or g.title) ..
                            ": type /wf prof " .. g.profWord .. " (or pick it in the chapter picker).")
                        break
                    end
                end
                if self.profHinted[g.key] then break end
            end
        end
    end
end

-- Gathering loops by short name (/wf farm hyjal).
function WF:FarmList()
    local out = {}
    for _, g in ipairs(self.guides or {}) do
        if g.farm and g.faction == UnitFactionGroup("player") then out[#out + 1] = g end
    end
    return out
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
    local full = n ~= nil and n >= max
    -- Say so: with a full log every pick-up is passed over in silence, and
    -- the route looks as if it had nothing to offer.
    if full and self.Print then
        local now = GetTime and GetTime() or 0
        if (self.fullWarnAt or -1000) + 300 <= now then
            self.fullWarnAt = now
            self:Print("Your quest log is full (" .. n .. " of " .. max .. "). No pick-ups can be shown until you hand in or abandon a quest.")
        end
    end
    return full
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
    -- A step inside a dungeon or Blackrock Mountain points at the way in.
    -- Once you are in there, that spot is behind you: no arrow, the text says
    -- where to go.
    if s and s.indoors and (IsInInstance() or (GetRealZoneText and GetRealZoneText() == s.indoors)) then
        routeCache.s, routeCache.vi, routeCache.free, routeCache.t, routeCache.pts = s, self.viaIndex, nil, now, nil
        return nil
    end
    if s then
        local map = s.zone and self:ZoneID(s.zone)
        -- The data sometimes knows only one of a quest's objectives. When
        -- part of the quest is done but not all of it, the game's own marker
        -- for what is left beats the one fixed spot the step was written with.
        local fixed = map and s.x
        -- A gathering loop: on its continent, aim along the line.
        if s.t == "farm" and self.guide and self.guide.loop then
            local m, x, y = self:LoopTrack(self.guide)
            if m then
                final = { m, x, y, loop = true }
                fixed = false
            end
        end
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
            -- A long way off: lead to the boat if it is over the sea, and to
            -- the flight master first when that saves the walk.
            if #pts == 1 then
                local gc, gn, gw = self:ToWorld(final[1], final[2], final[3])
                local pc, pn, pw = self:PlayerWorldFor(gc)
                local dock, lands, kind
                if pc and gc and pc ~= gc then
                    dock, lands, kind = self:Crossing(pc, pn, pw, gc, gn, gw)
                    if dock then
                        table.insert(pts, 1, { dock.map, dock[2] / 100, dock[3] / 100, via = { auto = true, travel = true, cross = true,
                            label = string.format("Go to %s in %s and take the %s to %s", dock[4], dock.zone or "?", kind, lands[4]) } })
                        gc, gn, gw = dock.c, dock.n, dock.w
                    end
                end
                local src, land, assume = self:Travel(gc, gn, gw, pc, pn, pw)
                self.travel = (src or dock) and { src = src, land = land, assume = assume, dock = dock, lands = lands } or nil
                if src then
                    table.insert(pts, 1, { src.map, src.x / 100, src.y / 100, via = { auto = true, travel = true,
                        label = string.format("Go to the flight master %s in %s and fly to %s (%s)%s%s", src.name, src.zone or "?",
                            land.zone or "?", land.name,
                            dock and string.format(", for the %s from %s to %s", kind, dock[4], lands[4]) or "",
                            assume and ". If you don't have that flight path, fly as near as you can" or "") } })
                end
            else
                self.travel = nil
            end
        end
    else
        local m, x, y = self:QuestPos(freeID)
        if m then pts = { { m, x, y } } end
    end
    routeCache.s, routeCache.vi, routeCache.free, routeCache.t, routeCache.pts = s, self.viaIndex, freeID, now, pts
    return pts
end

-- Getting to a far-off step. Every flight master your side can use is known
-- from the data; the ones you have are remembered from your flight map.
function WF:AddFlightMasters(faction, list)
    self.fm = self.fm or {}
    self.fm[faction] = list
end

function WF:Masters()
    local list = self.fm and self.fm[UnitFactionGroup("player") or ""]
    if not list then return nil end
    for _, m in ipairs(list) do
        if not m.c then
            m.zone = m.zone or self:AreaZone(m.az)
            m.map = m.zone and self:ZoneID(m.zone)
            if m.map then m.c, m.n, m.w = self:ToWorld(m.map, m.x / 100, m.y / 100) end
        end
    end
    return list
end

-- Ways across the sea. Routes: method.gg "All Travel Routes in WoW Forever"
-- (14 Oct 2026). Positions: the docks' own NPCs in the Forever quest data
-- (dock masters, zeppelin masters, harbour guards); the two piers at
-- Menethil and at Auberdine are given as one spot between them.
-- { side, kind, from, to, one-way }; a place is { area, x, y, name }.
local SW_HARBOR = { 1519, 22.0, 54.0, "Stormwind Harbor" }
local AUBERDINE = { 148, 32.6, 42.0, "Auberdine" }
local MENETHIL = { 11, 5.0, 60.5, "Menethil Harbor" }
local THERAMORE = { 15, 71.6, 56.1, "Theramore" }
local SOUTHSHORE = { 267, 50.7, 68.6, "Southshore" }
local RATCHET = { 17, 63.5, 38.6, "Ratchet" }
local BOOTY_BAY = { 33, 26.1, 73.4, "Booty Bay" }
local STEAMWHEEDLE = { 440, 67.0, 23.0, "Steamwheedle Port" }
local POWDERFUSE = { 16591, 79.5, 52.7, "Powderfuse Port" }
local ORGRIMMAR = { 14, 50.8, 13.5, "the Orgrimmar zeppelin tower" }
local UNDERCITY = { 85, 60.7, 58.9, "the Undercity zeppelin tower" }
local GROMGOL = { 33, 31.4, 29.9, "Grom'gol" }
local CROSSINGS = {
    { "Alliance", "boat", SW_HARBOR, AUBERDINE },
    { "Alliance", "boat", MENETHIL, THERAMORE },
    { "Alliance", "boat", AUBERDINE, MENETHIL, true },
    { "Alliance", "boat", SOUTHSHORE, AUBERDINE, true },
    { nil, "boat", RATCHET, BOOTY_BAY },
    { nil, "boat", STEAMWHEEDLE, POWDERFUSE },
    { "Horde", "zeppelin", ORGRIMMAR, UNDERCITY },
    { "Horde", "zeppelin", ORGRIMMAR, GROMGOL },
}

local function place(self, p)
    if not p.c then
        p.zone = p.zone or self:AreaZone(p[1])
        p.map = p.zone and self:ZoneID(p.zone)
        if p.map then p.c, p.n, p.w = self:ToWorld(p.map, p[2] / 100, p[3] / 100) end
    end
    return p.c ~= nil
end

-- The crossing that makes the whole trip shortest: where to board, where it lands.
function WF:Crossing(pc, pn, pw, gc, gn, gw)
    if not pc or not gc or pc == gc then return nil end
    local faction = UnitFactionGroup("player")
    local best, bestD, bestTo, bestKind
    local function consider(a, b, kind)
        if place(self, a) and place(self, b) and a.c == pc and b.c == gc then
            local d = math.sqrt((a.n - pn) ^ 2 + (a.w - pw) ^ 2) + math.sqrt((b.n - gn) ^ 2 + (b.w - gw) ^ 2)
            if not bestD or d < bestD then best, bestD, bestTo, bestKind = a, d, b, kind end
        end
    end
    for _, x in ipairs(CROSSINGS) do
        if not x[1] or x[1] == faction then
            consider(x[3], x[4], x[2])
            if not x[5] then consider(x[4], x[3], x[2]) end
        end
    end
    return best, bestTo, bestKind
end

-- Returns the flight master to walk to and the one to fly to, when flying
-- saves a good part of the trip; nil when walking straight there is as good.
function WF:Travel(gc, gn, gw, pc, pn, pw)
    if not gc or gc ~= pc then return nil end
    local d = math.sqrt((gn - pn) ^ 2 + (gw - pw) ^ 2)
    if d < 900 then return nil end
    local list = self:Masters()
    local known = self.char and self.char.taxi
    if not list then return nil end
    known = known or {}
    -- Until you have opened a flight map on this continent nothing is known
    -- about your flight paths here: suggest the obvious flight and say so.
    local assume = true
    for _, k in ipairs(known) do if k[1] == gc then assume = false break end end
    local src, srcD, land, landD
    for _, m in ipairs(list) do
        if m.c == gc then
            local have = assume
            for _, k in ipairs(known) do
                if k[1] == m.c and math.sqrt((k[2] - m.n) ^ 2 + (k[3] - m.w) ^ 2) <= 150 then have = true break end
            end
            if have then
                local dp = math.sqrt((m.n - pn) ^ 2 + (m.w - pw) ^ 2)
                local dg = math.sqrt((m.n - gn) ^ 2 + (m.w - gw) ^ 2)
                if not srcD or dp < srcD then src, srcD = m, dp end
                if not landD or dg < landD then land, landD = m, dg end
            end
        end
    end
    if not src or not land or src == land then return nil end
    if srcD + landD > d * 0.7 then return nil end
    return src, land, assume
end

-- A small picture of what the arrow is doing, kept in saved variables on
-- every reload or exit, so a problem can be read afterwards without anyone
-- having to save a report first.
function WF:LiveRecord(distText)
    if not self.db then return end
    local r = self:Route()
    local legs = {}
    for _, pt in ipairs(r or {}) do
        local c = self:ToWorld(pt[1], pt[2], pt[3])
        legs[#legs + 1] = string.format("%s map %s cont %s %.3f,%.3f", pt.via and (pt.via.cross and "dock" or pt.via.travel and "fly" or "via") or "target",
            tostring(pt[1]), tostring(c), pt[2] or 0, pt[3] or 0)
    end
    local s = self:Shown()
    -- Once a minute, out of combat: the character as it stands (see Snapshot).
    local now = GetTime and GetTime() or 0
    if (self.snapAt or -100) + 60 <= now and not (InCombatLockdown and InCombatLockdown()) then
        self.snapAt = now
        pcall(self.Snapshot, self)
    end
    local map = C_Map.GetBestMapForUnit("player")
    local info = map and C_Map.GetMapInfo(map)
    local c1, n1, w1 = self:PlayerWorld()
    local ua, ub, _, ui = try(UnitPosition, "player")
    local approx = self.posApprox
    local list = self.db.live or {}
    distText = tostring(distText) .. string.format(" | raw pos %s,%s inst %s order %s | zone text %s%s", ua and math.floor(ua) or "-",
        ub and math.floor(ub) or "-", tostring(ui), tostring(self.db.upos), tostring(GetRealZoneText and GetRealZoneText()),
        approx and " (approximate position)" or "")
    local line = string.format("%s v%s | arrow says: %s | step: %s | chapter: %s | zone %s -> map %s | you: map %s (%s, parent %s) cont %s %s,%s | route: %s | instance %s",
        date("%m-%d %H:%M:%S"), tostring(self.version), tostring(distText),
        s and ("#" .. tostring(self.stepIndex) .. " " .. tostring(s.text or s.name)) or "none",
        self.guide and tostring(self.guide.title) or "none", s and tostring(s.zone) or "-", s and s.zone and tostring(self:ZoneID(s.zone)) or "-",
        tostring(map), tostring(info and info.name), tostring(info and info.parentMapID), tostring(c1),
        n1 and math.floor(n1) or "-", w1 and math.floor(w1) or "-", #legs > 0 and table.concat(legs, " > ") or "none",
        tostring(IsInInstance and IsInInstance()) .. " | " .. tostring(s and s.t) .. " q" .. tostring(s and s.q)
            .. (s and s.q and ((inLog(s.q) and " in log" or " not in log") .. (ready(s.q) and " ready" or "")) or "")
            .. " lvl " .. tostring(UnitLevel("player")) .. " key " .. tostring(self.guide and self.guide.key)
            .. " pin " .. tostring(self.char and self.char.pin) .. " | subzone " .. tostring(GetSubZoneText and GetSubZoneText()) .. " | at dungeon " .. tostring(self.hereKey) .. " | settled in " .. tostring(self.char and self.char.cur)
            .. self:StandingNote(true))
    -- keep a line only when the picture changed (ignoring the clock)
    local key = line:sub(16):gsub("cont %S+ %S+,%S+ |", ""):gsub("%d+ yd", "yd"):gsub("raw pos %S+ ", "")
    if key ~= self.liveKey then
        self.liveKey = key
        list[#list + 1] = line
        while #list > 40 do table.remove(list, 1) end
        self.db.live = list
    end
end

-- The checkpoint you are currently heading for, if any.
function WF:CurrentVia()
    if self.navActive then return nil end -- following a learned path instead
    local pts = self:Route()
    return pts and pts[1] and pts[1].via or nil
end

-- Forget the remembered route so the next look works it out afresh.
function WF:ClearRoute()
    routeCache.t = nil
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
pcall(ev.RegisterEvent, ev, "ZONE_CHANGED")
pcall(ev.RegisterEvent, ev, "PLAYER_LOGOUT")
pcall(ev.RegisterEvent, ev, "ZONE_CHANGED_INDOORS")
pcall(ev.RegisterEvent, ev, "SUPER_TRACKING_CHANGED")
pcall(ev.RegisterEvent, ev, "QUEST_WATCH_LIST_CHANGED")
pcall(ev.RegisterEvent, ev, "TAXIMAP_OPENED")
pcall(ev.RegisterEvent, ev, "TAXIMAP_CLOSED")
pcall(ev.RegisterEvent, ev, "ADDON_ACTION_BLOCKED")
pcall(ev.RegisterEvent, ev, "ADDON_ACTION_FORBIDDEN")
pcall(ev.RegisterEvent, ev, "HEARTHSTONE_BOUND")
pcall(ev.RegisterEvent, ev, "UI_INFO_MESSAGE")
pcall(ev.RegisterEvent, ev, "UPDATE_FACTION")
pcall(ev.RegisterEvent, ev, "TRADE_SKILL_SHOW")
pcall(ev.RegisterEvent, ev, "TRADE_SKILL_UPDATE")
pcall(ev.RegisterEvent, ev, "TRADE_SKILL_LIST_UPDATE")
pcall(ev.RegisterEvent, ev, "CHAT_MSG_SYSTEM")
pcall(ev.RegisterEvent, ev, "SKILL_LINES_CHANGED")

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
    if event == "QUEST_ACCEPTED" then
        WF.safe(WF.SettleByQuest)(WF, ...)
        local a, b = ...
        local id = b or a
        C_Timer.After(1, function() WF.safe(WF.ProfHint)(WF, id) end)
    end
    if event == "PLAYER_LOGOUT" then
        -- Leaving or reloading: keep a picture of the character (level,
        -- place, quest log, finished quests) so a routing problem can be
        -- replayed afterwards exactly as it was.
        pcall(WF.Snapshot, WF)
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        WF:LoadChar()
        WF.guide = WF:PickGuide()
        WF.adoptNow = true -- look at where you are standing
        C_Timer.After(3, function() WF.safe(WF.Reevaluate)(WF, true) end)
        C_Timer.After(8, function() WF.safe(WF.EliteNotice)(WF) end)
        C_Timer.After(5, function() WF.safe(WF.StandingCheck)(WF) end)
        C_Timer.After(12, function() WF.safe(WF.ProfHint)(WF) end)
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
    if event == "TAXIMAP_OPENED" then
        WF:ReadTaxiMap()
        if WF.TaxiPointer then WF.safe(WF.TaxiPointer)(WF, true) end
        return
    end
    if event == "TAXIMAP_CLOSED" then
        if WF.TaxiPointer then WF.safe(WF.TaxiPointer)(WF, false) end
        return
    end
    if event == "UPDATE_FACTION" then WF.safe(WF.StandingCheck)(WF) return end
    if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" or event == "TRADE_SKILL_LIST_UPDATE" then
        WF.safe(WF.ReadRecipes)(WF)
        queueRefresh()
        return
    end
    if event == "CHAT_MSG_SYSTEM" then WF.safe(WF.RecipeMessage)(WF, (...)) return end
    if event == "SKILL_LINES_CHANGED" then
        WF.skillCache = nil
        queueRefresh()
        return
    end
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
    local prof = msg:match("^prof%s*(.*)$")
    if prof then
        if prof == "off" or prof == "stop" then
            local g = WF.chapters and WF.chapters[1]
            if g and g.pinned and g.prof then WF:PinChapter(nil) else WF:Print("No profession chapter is on.") end
            return
        end
        local list = WF:ProfList()
        if prof ~= "" and prof ~= "all" then
            local pick
            for _, e in ipairs(list) do
                local g = e.g
                if g.profWord == prof then pick = g break end
            end
            if not pick then
                for _, e in ipairs(list) do
                    local g = e.g
                    if g.profWord:find(prof, 1, true) or g.title:lower():find(prof, 1, true) or g.prof:lower():find(prof, 1, true) then
                        pick = g
                        break
                    end
                end
            end
            if pick then WF:PinChapter(pick.key) return end
            WF:Print("No profession chapter matches \"" .. prof .. "\".")
        end
        -- The list: yours first.
        local mine, other = {}, {}
        for _, e in ipairs(list) do
            local t = e.have and mine or other
            t[#t + 1] = "/wf prof " .. e.g.profWord .. "  (" .. e.g.title .. ")"
        end
        WF:Print("Profession quest chapters" .. (#mine > 0 and " for your professions:" or ":"))
        for _, line in ipairs(#mine > 0 and mine or other) do WF:Print("  " .. line) end
        if #mine > 0 and #other > 0 then WF:Print("Others: /wf prof all") end
        if prof == "all" then for _, line in ipairs(other) do WF:Print("  " .. line) end end
        WF:Print("/wf prof off goes back to the route.")
        return
    end
    local farm = msg:match("^farm%s*(.*)$")
    if farm then
        local list = WF:FarmList()
        if farm == "off" or farm == "stop" then
            local g = WF.chapters and WF.chapters[1]
            if g and g.pinned and g.loop then WF:PinChapter(nil) else WF:Print("No gathering loop is on.") end
            return
        end
        local pick
        for _, g in ipairs(list) do
            if farm ~= "" and (g.farm:find(farm, 1, true) or g.title:lower():find(farm, 1, true)) then pick = g break end
        end
        if pick then
            WF:PinChapter(pick.key)
        else
            local names = {}
            for _, g in ipairs(list) do names[#names + 1] = (g.farm:gsub("^mine%-", "")) end
            WF:Print("Gathering loops: /wf farm " .. table.concat(names, ", /wf farm ") .. ". /wf farm off stops.")
        end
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
        WF:Print("/wf opens the settings window. Commands: prof [name|off], farm <hyjal|winterspring|epl|off>, reeval, debug, mark <note>, arrive <yards>, auto, free, line, mini, path, record, lock, skip, reset, export, clearlog, show, hide")
    else
        WF:Print("unknown command. Try /wf")
    end
end)
