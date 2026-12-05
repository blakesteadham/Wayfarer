-- Wayfarer: dungeon walkthroughs.
--
-- Inside an instance the game gives addons no player position, so there can
-- be no arrow or drawn path in here. What this does instead:
--   * a written walkthrough, one step on screen at a time (< and > move it);
--   * it follows you by sub-zone name and by boss deaths, so it stays in step
--     without clicking when those fire;
--   * target or mouse over a mob the walkthrough has a note on and the note
--     shows in the window;
--   * it records sub-zones, bosses and elite mobs you meet, so the next
--     version of a walkthrough can be corrected from a real run.
local _, WF = ...

WF.dungeons = {}

function WF:AddDungeon(d)
    d.mobs = d.mobs or {}
    self.dungeons[#self.dungeons + 1] = d
end

local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

local function note(self, kind, text)
    local log = self.db and self.db.dlog
    if not log then return end
    log[#log + 1] = date("%H:%M:%S") .. "|" .. kind .. "|" .. tostring(text)
    while #log > 500 do table.remove(log, 1) end
end

local function current()
    local inInst, kind = IsInInstance()
    if not inInst or (kind ~= "party" and kind ~= "raid") then return nil end
    local name = try(GetInstanceInfo)
    local zone = try(GetRealZoneText)
    for _, d in ipairs(WF.dungeons) do
        for _, n in ipairs(d.names) do
            if n == name or n == zone then return d, name end
        end
    end
    return nil, name
end

local function save(self)
    if self.char and self.dng then
        self.char.dng = { key = self.dng.key, i = self.dngIndex, t = time() }
    end
end

-- The sub-zone a step belongs to: its own, or the nearest one named before it.
local function sectionOf(d, i)
    for j = i, 1, -1 do
        if d.steps[j].sub then return d.steps[j].sub, j end
    end
end

function WF:DungeonSync()
    local d = self.dng
    if not d then return end
    local sub = try(GetSubZoneText) or ""
    if sub == "" or sub == self.dngSub then return end
    self.dngSub = sub
    note(self, "sub", sub)
    if sectionOf(d, self.dngIndex) == sub then return end
    for j, st in ipairs(d.steps) do
        if st.sub == sub then
            local ok = j > self.dngIndex
            if not ok then
                -- Going back is only right when you are entering a wing you
                -- have not done: none of its bosses dead yet. Walking back
                -- through an area you cleared must not rewind the walkthrough.
                ok = true
                local w = j
                while w > 1 and not d.steps[w].wing do w = w - 1 end
                local k = w
                repeat
                    local b = d.steps[k].boss
                    if b and self.dngDead and self.dngDead[b] then ok = false end
                    k = k + 1
                until not d.steps[k] or d.steps[k].wing
            end
            if ok then
                self.dngIndex = j
                save(self)
            end
            break
        end
    end
    if self.UpdateText then self:UpdateText() end
end

function WF:CheckDungeon()
    if not self.db then return end
    self.db.dlog = self.db.dlog or {}
    local d, name = current()
    if d and self.dng ~= d then
        self.dng = d
        local saved = self.char and self.char.dng
        local fresh = saved and saved.key == d.key and (time() - (saved.t or 0)) < 6 * 3600
        self.dngIndex = fresh and math.min(saved.i or 1, #d.steps) or 1
        self.dngSub, self.dngTip, self.dngPins = nil, nil, nil
        note(self, "enter", (name or "?") .. " at step " .. self.dngIndex)
        self:Print("Dungeon walkthrough: " .. d.name .. ". Use < and > on the guide window to step through it; Shift-click jumps a whole section.")
    elseif not d and self.dng then
        save(self)
        note(self, "leave", self.dng.name)
        self.dng, self.dngTip = nil, nil
    elseif not d and name and IsInInstance() and self.lastNoGuide ~= name then
        self.lastNoGuide = name
        note(self, "enter-unwritten", name)
    end
    if self.dng then self:DungeonSync() end
    if self.UpdateText then self:UpdateText() end
end

-- < and > inside a dungeon really move the walkthrough (there is nothing to
-- preview against). Shift: jump to the next or previous section.
function WF:DungeonMove(dir)
    local d = self.dng
    if not d then return end
    local i = self.dngIndex
    if IsShiftKeyDown and IsShiftKeyDown() then
        local j = i + dir
        while d.steps[j] and not d.steps[j].sub do j = j + dir end
        if d.steps[j] then i = j end
    else
        i = math.max(1, math.min(#d.steps, i + dir))
    end
    self.dngIndex = i
    save(self)
    if self.UpdateText then self:UpdateText() end
end

function WF:DungeonBossDead(name)
    local d = self.dng
    if not d or not name then return end
    -- Inside an instance this client hands out unit names as "secret"
    -- values: they cannot be compared or used to look anything up.
    if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return end
    for j, st in ipairs(d.steps) do
        if st.boss == name then
            if not (self.dngDead and self.dngDead[name]) then
                self.dngDead = self.dngDead or {}
                self.dngDead[name] = true
                note(self, "boss", name)
                if j >= self.dngIndex - 1 and d.steps[j + 1] then
                    self.dngIndex = j + 1
                    save(self)
                end
                if self.UpdateText then self:UpdateText() end
            end
            return
        end
    end
end

local function lookAt(self, unit)
    local d = self.dng
    if not d then return end
    local name = try(UnitName, unit)
    if type(name) ~= "string" then return end
    -- Inside instances this client hands addons unit names as "secret"
    -- values that cannot be compared or used as table keys. Nothing can be
    -- looked up from one, so there are no target notes in that case.
    if issecretvalue and issecretvalue(name) then return end
    if not pcall(function() return d.mobs[name] end) then return end
    local class = try(UnitClassification, unit)
    if class == "elite" or class == "rareelite" or class == "worldboss" or class == "rare" then
        self.dngSeen = self.dngSeen or {}
        if not self.dngSeen[name] then
            self.dngSeen[name] = true
            note(self, "mob", name .. "|" .. tostring(try(UnitLevel, unit)) .. "|" .. tostring(class) .. "|" .. tostring(self.dngSub))
        end
    end
    if d.mobs[name] and self.dngTip ~= name then
        self.dngTip = name
        if self.UpdateText then self:UpdateText() end
    end
    -- A boss you are looking at that is dead counts as killed (backup for
    -- clients that do not send an encounter event).
    if unit == "target" and try(UnitIsDead, unit) then self:DungeonBossDead(name) end
end

function WF:DungeonText()
    local f, d = self.frame, self.dng
    local st = d.steps[self.dngIndex]
    local lines = {}
    if st.text then lines[1] = st.text end
    for _, tip in ipairs(st.tips or {}) do lines[#lines + 1] = "|cffffd100-|r " .. tip end
    for id, text in pairs(st.quests or {}) do
        if try(C_QuestLog.GetLogIndexForQuestID, id) then lines[#lines + 1] = "|cff66ccffQuest:|r " .. text end
    end
    if self.dngTip and d.mobs[self.dngTip] then
        lines[#lines + 1] = "|cffff7755" .. self.dngTip .. ":|r " .. d.mobs[self.dngTip]
    end
    f.title:SetText(st.boss and ("Boss: " .. st.boss) or st.h or d.name)
    f.sub:SetText(table.concat(lines, "\n"))
    local sec = sectionOf(d, self.dngIndex)
    f.chapter:SetText(string.format("%s%s  %d/%d", d.name, sec and (" - " .. sec) or "", self.dngIndex, #d.steps))
    f.skip:Hide()
    f.run:Hide()
    f.back:Show()
    f.fwd:Show()
end

-- Boss positions on the dungeon's own map, in walkthrough order. They come
-- from the game's encounter list (the same data its map uses for boss
-- icons), so nothing here is hand-placed. Nil when this client has none.
function WF:DungeonPins(mapID)
    local d = self.dng
    if not d or not mapID then return nil end
    self.dngPins = self.dngPins or {}
    local c = self.dngPins[mapID]
    if c == nil then
        c = false
        local list = C_EncounterJournal and try(C_EncounterJournal.GetEncountersOnMap, mapID)
        local info = C_Map and try(C_Map.GetMapInfo, mapID)
        note(self, "map", mapID .. "|" .. tostring(info and info.name) .. "|encounters " .. tostring(type(list) == "table" and #list or "unavailable"))
        if type(list) == "table" and #list > 0 then
            local order, tips, n = {}, {}, 0
            for _, st in ipairs(d.steps) do
                if st.boss then
                    n = n + 1
                    order[st.boss], tips[st.boss] = n, st.tips
                end
            end
            c = {}
            for _, e in ipairs(list) do
                local name = e.encounterID and try(EJ_GetEncounterInfo, e.encounterID)
                if type(name) == "string" and e.mapX and e.mapY then
                    c[#c + 1] = { name = name, x = e.mapX, y = e.mapY, order = order[name] or (50 + #c), tips = tips[name] }
                    note(self, "pin", string.format("%s|%.3f|%.3f|%s", name, e.mapX, e.mapY, tostring(order[name])))
                end
            end
            table.sort(c, function(a, b) return a.order < b.order end)
            if #c == 0 then c = false end
        end
        self.dngPins[mapID] = c
    end
    return c or nil
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "ENCOUNTER_END",
    "BOSS_KILL", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_REGEN_ENABLED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, ...)
    -- The combat log is deliberately not used: this client reserves it for
    -- Blizzard's own interface and flags an addon that asks for it. Boss
    -- deaths come from the encounter events and from looking at the corpse.
    local a, b, _, _, e5 = ...
    WF.safe(function()
        if event == "ENCOUNTER_END" then
            -- Any boss killed in any dungeon: remember that this character
            -- has run the place, so its stop in the route counts as done.
            if e5 == 1 then WF:NoteDungeonRun() end
            if WF.dng then
                note(WF, "encounter", tostring(b) .. "|" .. tostring(e5))
                if e5 == 1 then WF:DungeonBossDead(b) end
            end
        elseif event == "BOSS_KILL" then
            WF:NoteDungeonRun()
            if WF.dng then WF:DungeonBossDead(b) end
        elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_REGEN_ENABLED" then
            lookAt(WF, "target")
        elseif event == "UPDATE_MOUSEOVER_UNIT" then
            lookAt(WF, "mouseover")
        elseif event == "PLAYER_ENTERING_WORLD" then
            C_Timer.After(2, function() WF.safe(WF.CheckDungeon)(WF) end)
        else
            WF:CheckDungeon()
        end
    end)()
end)
