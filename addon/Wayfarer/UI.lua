-- Wayfarer: the step frame, the arrow, the world map line, the export box.
local _, WF = ...
local try = WF.try

local sqrt, pi, floor = math.sqrt, math.pi, math.floor
local atan2 = math.atan2

-- The arrow is a sheet of 64 pre-rendered 3D frames, one per 5.6 degrees.
local ARROW_TEX = "Interface\\AddOns\\Wayfarer\\Media\\arrow.tga"
local FRAMES, COLS = 64, 8

local BALL_TEX = "Interface\\AddOns\\Wayfarer\\Media\\ball.tga"
local DISC_TEX = "Interface\\AddOns\\Wayfarer\\Media\\disc.tga"

local function drawArrow(holder, angle, r, g, b)
    local idx = floor((angle % (2 * pi)) / (2 * pi) * FRAMES + 0.5) % FRAMES
    local col, row = idx % COLS, floor(idx / COLS)
    holder.tex:SetTexCoord(col / COLS, (col + 1) / COLS, row / COLS, (row + 1) / COLS)
    holder.tex:SetVertexColor(r, g, b)
    holder.tex:Show()
    holder.ball:Hide()
    holder.shadow:Hide()
    holder.bounce = false
end

-- The sphere: bouncing when you have arrived, still and gray when there is
-- nothing to point at.
local function placeBall(holder, height)
    holder.ball:SetPoint("CENTER", holder, "CENTER", 0, -9 + height)
    local squeeze = 1 - height / 40
    holder.shadow:SetSize(30 * squeeze, 30 * squeeze)
    holder.shadow:SetAlpha(0.85 * squeeze)
end

local function drawBall(holder, r, g, b, bounce)
    holder.tex:Hide()
    holder.ball:SetVertexColor(r, g, b)
    holder.ball:Show()
    holder.shadow:Show()
    if not bounce then placeBall(holder, 4) end
    holder.bounce = bounce
end

local verbs = { accept = "Accept", turnin = "Turn in", ["do"] = "Quest", ["goto"] = "Travel", note = "Note", level = "Level", farm = "Farm", skill = "Skill", learn = "Learn",
    fp = "Flight path", home = "Inn" }

function WF:UpdateText()
    local f = self.frame
    if not f then return end
    f.hints, f.hintWarn = false, false
    if self.dng and self.DungeonText then
        -- Inside a dungeon with a walkthrough: that takes over the window.
        self:DungeonText()
        -- Walkthrough tips can be ticked too (a reminder only; it moves nothing).
        self:RenderLines("dng:" .. self.dng.key .. ":" .. tostring(self.dngIndex), false, false)
        self:Layout()
        return
    end
    local s, index, viewing = self:Shown()
    local via = s and self:CurrentVia()
    if s and via then
        -- Heading for a checkpoint first: say so, and what comes after it.
        f.title:SetText(via.label or "Head to the entrance")
        f.sub:SetText("Then: " .. (s.text or s.name or ""))
        f.chapter:SetText(string.format("%s  %d/%d", self.guide.title or "", index, #self.guide.steps))
    elseif s then
        f.title:SetText(s.text or (verbs[s.t] or "") .. " " .. (s.name or ""))
        local sub
        if s.t == "do" then sub = self:ObjectiveLines(self:QID(s)) end
        if s.t == "turnin" and self:Leftover(s) then
            -- Not ready to hand in: show what is still open instead.
            f.title:SetText("First finish " .. (s.name or "this quest"))
            sub = self:ObjectiveLines(self:QID(s))
        end
        if s.t == "level" then
            local xp, max = UnitXP("player") or 0, UnitXPMax("player") or 1
            sub = string.format("%d%% of the way through level %d", math.floor(xp / max * 100), UnitLevel("player"))
            if s.name then sub = sub .. "\n" .. s.name end
        end
        if not sub and s.name then sub = (verbs[s.t] or "") .. ": " .. s.name end
        if s.fp then sub = "Talk to the flight master. It ticks off when the path is learned or the flight map opens." end
        if s.inn then sub = "Ask the innkeeper to make this inn your home. Skip if you would rather keep your current one." end
        if s.minLevel and UnitLevel("player") < s.minLevel then
            sub = "Needs level " .. s.minLevel
        end
        f.sub:SetText(sub or "")
        f.hints, f.hintWarn = self:StepHints(s)
        if viewing then
            local where = self.stepIndex and ("you are on " .. self.stepIndex) or "guide complete"
            f.chapter:SetText(string.format("|cffffd100Viewing %d/%d|r  (%s)", index, #self.guide.steps, where))
        else
            f.chapter:SetText(string.format("%s  %d/%d", self.guide.title or "", index, #self.guide.steps))
        end
    else
        local id = self:FreeQuest()
        if id then
            f.title:SetText(try(C_QuestLog.GetTitleForQuestID, id) or "Tracked quest")
            f.sub:SetText(self:ObjectiveLines(id) or "Ready to turn in")
        elseif self.guide and not self.db.free then
            f.title:SetText("End of the written route")
            f.sub:SetText("The next chapter isn't written yet. Track a quest to get an arrow.")
        else
            f.title:SetText("No quest tracked")
            f.sub:SetText("Track a quest to get an arrow")
        end
        if id and self.freeFallback then
            f.chapter:SetText("Nearest quest; tracked one has no marker")
        else
            f.chapter:SetText(self.db.free and "Free mode" or "")
        end
    end
    local guided = self.guide ~= nil and not self.db.free
    f.skip:SetShown(guided and s ~= nil)
    f.skip:SetText((viewing and self:IsSkipped(index)) and "Restore" or "Skip")
    f.run:SetShown(guided and s ~= nil and s.gate and not viewing or false)
    f.back:SetShown(guided)
    f.fwd:SetShown(guided)
    -- Lines can be clicked to tick them off while you are on a real step.
    local live = guided and s ~= nil and not via
    self:RenderLines(live and self:StepKey(index) or nil, live and not viewing, live)
    self:Layout()
end

---------------------------------------------------------------------------
-- Clickable lines. Every line under the step title is its own row: click
-- it to tick it off. Tick every line of the step and the step is marked
-- complete; click a quest under "While you're here" and that quest's step
-- is marked complete. Ticks are remembered per character.
---------------------------------------------------------------------------

local TICK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12:0:0|t "

local function plain(t)
    return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Counts change as you progress ("3/10"), so they are left out of the name a
-- tick is remembered under.
local function lineKey(t)
    return (plain(t):gsub("%d+", "#"))
end

-- Every click on the window is noted (what was clicked, which step before
-- and after, where the arrow pointed before and after) for the debug report.
local function target()
    local r = WF:Route()
    local last = r and r[#r]
    return last and string.format("%s %.1f,%.1f", tostring(last[1]), (last[2] or 0) * 100, (last[3] or 0) * 100) or "none"
end
local function noteClick(what, before, beforeTarget)
    local db = WF.db
    if not db then return end
    db.clicks = db.clicks or {}
    WF:ClearRoute()
    db.clicks[#db.clicks + 1] = string.format("%s | %s | step %s -> %s | arrow %s -> %s | now: %s", date("%H:%M:%S"), what,
        tostring(before), tostring(WF.stepIndex), beforeTarget, target(), tostring(WF.step and (WF.step.text or WF.step.name)))
    while #db.clicks > 40 do table.remove(db.clicks, 1) end
end

local function rowClick(row)
    local before, beforeTarget = WF.stepIndex, target()
    local r0 = row.data
    WF.rowClickInner(row)
    noteClick("line: " .. tostring(r0 and r0.text) .. (row.ctx and "" or " (not live)"), before, beforeTarget)
end

function WF.rowClickInner(row)
    local r, ctx = row.data, row.ctx
    if not r or r.label or not ctx then return end
    if r.stepIndex then
        WF:MarkStep(r.stepIndex)
        return
    end
    -- A line that is one part of a multi-part quest: finish that part's step,
    -- so the arrow moves on to the next part.
    if r.own and row.canComplete then
        local i = WF:ObjectiveStep(plain(r.text))
        if i then
            WF:MarkStep(i)
            return
        end
    end
    local ticks = WF.char and WF.char.ticks
    if not ticks then return end
    ticks[ctx] = ticks[ctx] or {}
    local k = lineKey(r.text)
    ticks[ctx][k] = not ticks[ctx][k] or nil
    if r.own and row.canComplete then
        local all = true
        for _, o in ipairs(row.owner.rowData) do
            -- a line the game already shows as finished (green) counts as ticked
            if o.own and not ticks[ctx][lineKey(o.text)] and not o.text:find("^|cff55dd55") then all = false break end
        end
        if all then
            ticks[ctx] = nil
            WF:Skip()
            return
        end
    end
    WF:UpdateText()
end

function WF:RenderLines(ctx, canComplete, withAlso)
    local f = self.frame
    local text = f.sub:GetText() or ""
    f.sub:SetText("")
    local data = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do
        if line ~= "" then data[#data + 1] = { text = line, own = true } end
    end
    -- Plain instructions for the step: read-only lines under its objectives.
    for _, line in ipairs(type(f.hints) == "table" and f.hints or {}) do
        local isWarn = f.hintWarn == true and line:find("^You don't have")
        data[#data + 1] = { text = (isWarn and "|cffff7060" or "|cffb0b0b0") .. line .. "|r", label = true }
    end
    local list = withAlso and self:AlsoHereList()
    if list then
        data[#data + 1] = { text = "|cff999999While you're here:|r", label = true }
        for _, e in ipairs(list) do
            data[#data + 1] = { text = "|cffffd100" .. e.name .. "|r", stepIndex = e.index }
            for line in (e.lines .. "\n"):gmatch("(.-)\n") do
                if line ~= "" then data[#data + 1] = { text = "  " .. line } end
            end
        end
    end
    if self.char and ctx then self.char.ticks = self.char.ticks or {} end
    local ticked = ctx and self.char and self.char.ticks and self.char.ticks[ctx] or {}
    f.rows, f.rowData = f.rows or {}, data
    local width = f:GetWidth() - 78
    local total, prev = 0, nil
    for i, r in ipairs(data) do
        local row = f.rows[i]
        if not row then
            row = CreateFrame("Button", nil, f)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetPoint("TOPLEFT")
            row.text:SetJustifyH("LEFT")
            row.text:SetJustifyV("TOP")
            row.text:SetWordWrap(true)
            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.10)
            row.hl = hl
            row:SetScript("OnClick", WF.safe(rowClick))
            row.owner = f
            -- dragging on a line still moves the window
            row:RegisterForDrag("LeftButton")
            row:SetScript("OnDragStart", function() local h = f:GetScript("OnDragStart") if h then h(f) end end)
            row:SetScript("OnDragStop", function() local h = f:GetScript("OnDragStop") if h then h(f) end end)
            f.rows[i] = row
        end
        row.data, row.ctx, row.canComplete = r, ctx, canComplete
        local clickable = ctx ~= nil and not r.label
        row:EnableMouse(clickable)
        row.hl:SetShown(clickable)
        local shown = r.text
        if ticked[lineKey(r.text)] and not r.label and not r.stepIndex then
            shown = TICK .. "|cff777777" .. plain(r.text) .. "|r"
        end
        row.text:SetWidth(width)
        row.text:SetText(shown)
        local h = math.max(10, row.text:GetStringHeight())
        row:SetSize(width, h)
        row:ClearAllPoints()
        if prev then
            row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -1)
        else
            row:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -5)
        end
        row:Show()
        prev = row
        total = total + h + 1
    end
    for i = #data + 1, #f.rows do f.rows[i]:Hide() end
    f.rowsH = total
    -- The chapter line sits under the last row (it used to hang off the old
    -- single text block, which is now empty).
    f.chapter:ClearAllPoints()
    f.chapter:SetPoint("TOPLEFT", prev or f.title, "BOTTOMLEFT", 0, -5)
    f.chapter:SetPoint("RIGHT", f, "RIGHT", -112, 0)
    -- Clicking the step title marks the whole step complete.
    if not f.titleBtn then
        local b = CreateFrame("Button", nil, f)
        b:SetPoint("TOPLEFT", f.title, "TOPLEFT", 0, 0)
        b:SetPoint("BOTTOMRIGHT", f.title, "BOTTOMRIGHT", 0, 0)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.10)
        b:SetScript("OnClick", WF.safe(function(btn)
            local before, beforeTarget = WF.stepIndex, target()
            if btn.live then WF:Skip() end
            noteClick("title" .. (btn.live and "" or " (not live)"), before, beforeTarget)
        end))
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function() local h = f:GetScript("OnDragStart") if h then h(f) end end)
        b:SetScript("OnDragStop", function() local h = f:GetScript("OnDragStop") if h then h(f) end end)
        b:SetScript("OnEnter", function(btn)
            if not btn.live then return end
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText("Click to mark this step complete")
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.titleBtn = b
    end
    f.titleBtn.live = ctx ~= nil and canComplete and not self.dng
    f.titleBtn:EnableMouse(f.titleBtn.live and true or false)
end

-- Grow or shrink the window to fit however many objective lines there are.
function WF:Layout()
    local f = self.frame
    local body = f.rowsH or f.sub:GetStringHeight()
    local h = 9 + f.title:GetStringHeight() + 5 + body + (body > 0 and 4 or 0) + math.max(f.chapter:GetStringHeight(), 16) + 9
    f:SetHeight(math.max(74, h))
end

local function onUpdate(f, elapsed)
    f.snapT = (f.snapT or 0) + elapsed
    if f.snapT > 3 then
        f.snapT = 0
        WF:LiveRecord(f.dist and f.dist:GetText())
    end
    local holder = f.arrow
    if holder.bounce then
        holder.phase = (holder.phase or 0) + elapsed
        placeBall(holder, math.abs(math.sin(holder.phase * 5.2)) * 17)
    end
    f.t = (f.t or 0) + elapsed
    if f.t < 0.05 then return end
    f.t = 0

    local route = WF:Route()
    local first = route and route[1]
    local last = route and route[#route]
    local facing = GetPlayerFacing()
    -- Aim for the furthest point of the route that is on your continent:
    -- the step itself, or the dock when the step is over the sea.
    local gc, gn, gw, pc, pn, pw
    if route then
        for i = #route, 1, -1 do
            local c, n, w = WF:ToWorld(route[i][1], route[i][2], route[i][3])
            if c then
                local a, b, d = WF:PlayerWorldFor(c)
                if not gc or a == c then gc, gn, gw, pc, pn, pw = c, n, w, a, b, d end
                if a == c then break end
            end
        end
    end
    if not gc then pc, pn, pw = WF:PlayerWorld() end
    if WF.posApprox and gc then
        -- The game gives no position here (a city without a player map):
        -- the directions in the window still hold, the arrow cannot steer.
        local via = first and first.via
        local viaNow = via and (via.label or "checkpoint") or nil
        if viaNow ~= f.lastVia or WF.navActive then
            f.lastVia, WF.navActive = viaNow, false
            WF:UpdateText()
        end
        WF.draw = nil
        drawBall(f.arrow, 0.55, 0.55, 0.55, false)
        f.dist:SetText("no position")
        return
    end

    if not WF.mapLine then
        f.t3 = (f.t3 or 0) + 1
        if f.t3 >= 20 then
            f.t3 = 0
            WF:BuildMapLine()
        end
    end
    if not WF:Shown() then
        f.t2 = (f.t2 or 0) + 1
        if f.t2 >= 20 then
            f.t2 = 0
            WF:UpdateText()
        end
    end

    if not gc then
        WF.draw, WF.navActive = nil, false
        drawBall(f.arrow, 0.55, 0.55, 0.55, false)
        f.dist:SetText((IsInInstance and IsInInstance()) and "in dungeon" or "no marker")
        return
    end
    if not pc or pc ~= gc then
        WF.draw, WF.navActive = nil, false
        drawBall(f.arrow, 0.55, 0.55, 0.55, false)
        -- Inside a dungeon the game gives addons no position at all.
        f.dist:SetText((not pc and IsInInstance and IsInInstance()) and "in dungeon" or (pc and "other continent" or "far away"))
        return
    end

    local goalDist = sqrt((gn - pn) ^ 2 + (gw - pw) ^ 2)

    -- Prefer a path over ground that is known to be walkable; otherwise go
    -- straight (through any door checkpoint) and keep learning.
    local onLoop = first and first.loop
    local path = not onLoop and WF.db.pathing == true and WF.Nav:Path(pc, pn, pw, gn, gw) or nil
    local tn, tw, via, shown
    if path then
        tn, tw = WF.Nav:Aim(path, pn, pw)
        shown = WF.Nav:Remaining(path, pn, pw)
        WF.draw = path
    else
        local _, fn, fw = WF:ToWorld(first[1], first[2], first[3])
        tn, tw, via = fn, fw, first.via
        shown = sqrt((tn - pn) ^ 2 + (tw - pw) ^ 2)
        -- A gathering loop: the whole line on the minimap, not just the
        -- bit to the point the arrow aims at.
        WF.draw = (onLoop and WF.guide and WF:LoopDots(WF.guide)) or WF.Nav:Straight(route, pc, pn, pw)
    end

    local navNow = path ~= nil
    local viaNow = (not navNow) and via and (via.label or "checkpoint") or nil
    if viaNow ~= f.lastVia or navNow ~= WF.navActive then
        f.lastVia, WF.navActive = viaNow, navNow
        WF:UpdateText()
    end

    local dn, dw = tn - pn, tw - pw
    local dist = sqrt(dn * dn + dw * dw)
    local li = onLoop and WF.loopInfo
    if li then
        -- On a gathering loop: how far round you are, or how far off the line.
        f.dist:SetText(li.off > 40 and string.format("%d yd to line", math.floor(li.off)) or string.format("lap %d%%", math.floor(li.frac * 100)))
    else
        f.dist:SetText(string.format("%d yd", shown))
    end

    if via then
        -- Tick a checkpoint off when you reach it, or when you are already
        -- well past it (much nearer the destination than the checkpoint is).
        local viaToEnd = sqrt((gn - tn) ^ 2 + (gw - tw) ^ 2)
        if not via.auto and (dist < (via.r or 8) or goalDist < viaToEnd * 0.6) then
            WF:NextVia()
            return
        end
    else
        WF:Near(goalDist)
    end
    -- Standing at a quest giver for 20 seconds without getting the quest
    -- means it is not on offer yet: set it aside and carry on.
    local cur = WF.step
    if cur and cur.t == "accept" and not WF.view and not via and goalDist < 8 then
        f.linger = (f.lingerStep == cur) and (f.linger + 0.05) or 0
        f.lingerStep = cur
        if f.linger > 20 then
            f.linger = 0
            WF:Defer()
        end
    else
        f.linger, f.lingerStep = 0, nil
    end
    if not via and goalDist < (WF.db.arrive or 3) then
        drawBall(f.arrow, 0.3, 1, 0.3, true)
        return
    end
    if not facing then
        drawBall(f.arrow, 1, 0.82, 0, false)
        return
    end

    -- Bearing and facing are both measured counterclockwise from north.
    local angle = atan2(dw, dn) - facing
    local off = (angle + pi) % (2 * pi) - pi
    if off > -0.35 and off < 0.35 then
        drawArrow(f.arrow, angle, 0.3, 1, 0.3)
    else
        drawArrow(f.arrow, angle, 1, 0.82, 0)
    end
end

function WF:BuildUI()
    if self.frame then return end
    local f = CreateFrame("Frame", "WayfarerFrame", UIParent, "BackdropTemplate")
    self.frame = f
    f:SetSize(310, 74)
    -- Position is saved by the addon itself and anchored by the top-left
    -- corner, so the window grows downward and stays put across reloads.
    local pos = WF.db.pos
    if pos and pos.x and pos.y then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, -160)
    end
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    pcall(f.SetUserPlaced, f, false)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(s) if not WF.db.locked then s:StartMoving() end end)
    f:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local x, y = s:GetLeft(), s:GetTop()
        if x and y then
            WF.db.pos = { x = x, y = y }
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        end
    end)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
        f:SetBackdropColor(0, 0, 0, 0.55)
    end

    -- Left column: arrow with the distance underneath it.
    local arrow = CreateFrame("Frame", nil, f)
    arrow:SetSize(52, 52)
    arrow:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -3)
    arrow.tex = arrow:CreateTexture(nil, "ARTWORK")
    arrow.tex:SetAllPoints()
    arrow.tex:SetTexture(ARROW_TEX)
    arrow.tex:Hide()
    arrow.shadow = arrow:CreateTexture(nil, "BORDER")
    arrow.shadow:SetTexture(BALL_TEX)
    arrow.shadow:SetTexCoord(0.5, 1, 0, 1)
    arrow.shadow:SetPoint("CENTER", arrow, "CENTER", 0, -19)
    arrow.shadow:SetSize(30, 30)
    arrow.shadow:Hide()
    arrow.ball = arrow:CreateTexture(nil, "OVERLAY")
    arrow.ball:SetTexture(BALL_TEX)
    arrow.ball:SetTexCoord(0, 0.5, 0, 1)
    arrow.ball:SetSize(24, 24)
    arrow.ball:Hide()
    f.arrow = arrow

    f.dist = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.dist:SetPoint("TOP", arrow, "BOTTOM", 0, 1)
    f.dist:SetWidth(64)
    f.dist:SetJustifyH("CENTER")
    f.dist:SetWordWrap(false)

    -- Right column: three stacked lines that never overlap each other.
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 70, -9)
    f.title:SetPoint("RIGHT", f, "RIGHT", -26, 0)
    f.title:SetJustifyH("LEFT")
    f.title:SetJustifyV("TOP")
    f.title:SetWordWrap(true) -- show the whole instruction, on as many lines as it needs
    f.title:SetSpacing(2)

    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -5)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -8, 0)
    f.sub:SetJustifyH("LEFT")
    f.sub:SetJustifyV("TOP")
    f.sub:SetWordWrap(true)
    f.sub:SetSpacing(2)

    f.chapter = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.chapter:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -5)
    f.chapter:SetPoint("RIGHT", f, "RIGHT", -112, 0)
    f.chapter:SetJustifyH("LEFT")
    f.chapter:SetJustifyV("TOP")
    f.chapter:SetWordWrap(true)

    -- Top-right: open the settings window.
    local gear = CreateFrame("Button", nil, f)
    gear:SetSize(16, 16)
    gear:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
    gear.icon = gear:CreateTexture(nil, "ARTWORK")
    gear.icon:SetAllPoints()
    gear.icon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    gear:SetScript("OnClick", function() WF:ToggleOptions() end)
    gear:SetScript("OnEnter", function(s)
        gear.icon:SetVertexColor(1, 0.82, 0)
        GameTooltip:SetOwner(s, "ANCHOR_TOP")
        GameTooltip:SetText("Wayfarer settings")
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function()
        gear.icon:SetVertexColor(1, 1, 1)
        GameTooltip:Hide()
    end)

    -- Bottom-right controls: look back, look ahead, skip the current step.
    local function button(label, width, tip, onClick)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(width, 18)
        b:SetText(label)
        b:SetScript("OnClick", onClick)
        b:SetScript("OnEnter", function(s)
            GameTooltip:SetOwner(s, "ANCHOR_TOP")
            GameTooltip:SetText(tip)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end
    f.skip = button("Skip", 54, "Skip the current step", function() WF:Skip() end)
    f.skip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -5, 5)
    f.fwd = button(">", 22, "Look at the next step", function() WF:Browse(1) end)
    f.fwd:SetPoint("RIGHT", f.skip, "LEFT", -2, 0)
    f.back = button("<", 22, "Look at the previous step", function() WF:Browse(-1) end)
    f.back:SetPoint("RIGHT", f.fwd, "LEFT", -2, 0)

    f.run = button("Run it", 54, "Pick up this dungeon's quests and go", function() WF:RunDungeon() end)
    f.run:SetPoint("RIGHT", f.back, "LEFT", -2, 0)
    f.run:Hide()

    f:SetScript("OnUpdate", WF.safe(onUpdate))
    self:BuildMapLine()
    self.Nav:BuildMinimap()
    self:UpdateText()
end

---------------------------------------------------------------------------
-- World map (M): the leg you are on in gold, and the stops coming up after
-- it as numbered markers joined by a thinner blue line. Hover a marker to
-- read its step. Works on any map you open, so you can look ahead at a zone
-- you are not in yet.
---------------------------------------------------------------------------

local MAX_STOPS = 12

function WF:BuildMapLine()
    if self.mapLine then return true end
    if not (WorldMapFrame and WorldMapFrame.GetCanvas) then return false end
    local canvas = WorldMapFrame:GetCanvas()
    if not canvas then return false end
    local holder = CreateFrame("Frame", nil, canvas)
    holder:SetAllPoints(canvas)
    holder:SetFrameLevel(canvas:GetFrameLevel() + 1500)

    local lines, markers = {}, {}
    local stats = {}
    self.mapStats = stats
    self.mapLine = lines

    local function line(i)
        if not lines[i] then lines[i] = holder:CreateLine(nil, "ARTWORK") end
        return lines[i]
    end

    local function marker(i)
        local m = markers[i]
        if not m then
            m = CreateFrame("Frame", nil, holder)
            m:SetSize(22, 22)
            m:SetFrameLevel(math.min(holder:GetFrameLevel() + 5, 9990))
            -- A flat disc with a dark rim: easier to read than a shaded ball.
            m.rim = m:CreateTexture(nil, "BACKGROUND")
            m.rim:SetAllPoints()
            m.rim:SetTexture(DISC_TEX)
            m.rim:SetVertexColor(0, 0, 0, 0.95)
            m.fill = m:CreateTexture(nil, "ARTWORK")
            m.fill:SetPoint("TOPLEFT", 2, -2)
            m.fill:SetPoint("BOTTOMRIGHT", -2, 2)
            m.fill:SetTexture(DISC_TEX)
            m.num = m:CreateFontString(nil, "OVERLAY")
            m.num:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
            m.num:SetPoint("CENTER", 0, 0)
            m.num:SetTextColor(1, 1, 1)
            m:EnableMouse(true)
            m:SetScript("OnEnter", function(self2)
                GameTooltip:SetOwner(self2, "ANCHOR_RIGHT")
                GameTooltip:SetText(self2.tip or "", 1, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            m:SetScript("OnLeave", function() GameTooltip:Hide() end)
            markers[i] = m
        end
        return m
    end

    -- The map draws explored terrain, icons and so on as its own child
    -- frames at high frame levels. Anything drawn below them is covered up,
    -- so keep this overlay above whatever the map currently has.
    local function raise()
        local top = canvas:GetFrameLevel()
        local n = select("#", canvas:GetChildren())
        for i = 1, n do
            local child = select(i, canvas:GetChildren())
            if child ~= holder and child.GetFrameLevel then
                local lvl = child:GetFrameLevel()
                if lvl > top then top = lvl end
            end
        end
        stats.children, stats.topChild = n, top
        local want = math.min(top + 20, 9900)
        if holder:GetFrameLevel() ~= want then
            holder:SetFrameLevel(want)
            for _, m in ipairs(markers) do m:SetFrameLevel(want + 5) end
        end
    end

    local t, tr = 0, 1
    holder:SetScript("OnUpdate", WF.safe(function(_, elapsed)
        t = t + elapsed
        if t < 0.15 then return end
        tr = tr + t
        t = 0
        if tr >= 1 then
            tr = 0
            raise()
        end
        local usedL, usedM = 0, 0
        local open = WorldMapFrame:GetMapID()
        stats.open, stats.hit, stats.miss, stats.ticks = open, 0, 0, (stats.ticks or 0) + 1
        if open and WF.db.mapLine then
            local w, h = canvas:GetSize()
            local cs = canvas:GetScale()
            if not cs or cs <= 0 then cs = 1 end
            local thick = 2.5 / cs
            stats.w, stats.h, stats.cs = w, h, cs

            -- A position on some zone's map -> the same place on the open map.
            -- Same map: use it as is. Open map contains that zone (a
            -- continent view): place it inside the zone's rectangle. Anything
            -- else: go through world coordinates.
            local function toOpen(map, x, y)
                if not (map and x and y) then return nil end
                local ox, oy
                if map == open then
                    ox, oy = x, y
                else
                    local minX, maxX, minY, maxY = try(C_Map.GetMapRectOnMap, map, open)
                    if minX and maxX and maxX > minX and maxY > minY then
                        ox, oy = minX + x * (maxX - minX), minY + y * (maxY - minY)
                    else
                        local c, n, west = WF:ToWorld(map, x, y)
                        if c then
                            local _, pos = try(C_Map.GetMapPosFromWorldPos, c, CreateVector2D(n, west), open)
                            if pos then ox, oy = pos:GetXY() end
                        end
                    end
                end
                if not ox or ox < 0 or ox > 1 or oy < 0 or oy > 1 then
                    stats.miss = stats.miss + 1
                    return nil
                end
                stats.hit = stats.hit + 1
                return ox, oy
            end
            local function seg(x1, y1, x2, y2, r, g, b, a, thickness)
                usedL = usedL + 1
                local l = line(usedL)
                l:SetColorTexture(r, g, b, a)
                l:SetThickness(thickness)
                l:SetStartPoint("TOPLEFT", canvas, x1 * w, -y1 * h)
                l:SetEndPoint("TOPLEFT", canvas, x2 * w, -y2 * h)
                l:Show()
            end

            -- In a dungeon with a walkthrough: the boss route on the dungeon's
            -- own map, numbered in walkthrough order.
            local pins = WF.dng and WF.DungeonPins and WF:DungeonPins(open)
            stats.pins = pins and #pins or 0
            if pins then
                local prevPin, nextFound
                for _, pin in ipairs(pins) do
                    local dead = WF.dngDead and WF.dngDead[pin.name]
                    if prevPin then seg(prevPin.x, prevPin.y, pin.x, pin.y, 1, 0.82, 0, 0.8, thick) end
                    prevPin = pin
                    usedM = usedM + 1
                    local m = marker(usedM)
                    m:SetSize(22, 22)
                    m:SetScale(1 / cs)
                    m:ClearAllPoints()
                    m:SetPoint("CENTER", canvas, "TOPLEFT", pin.x * w * cs, -pin.y * h * cs)
                    m.num:SetText(pin.order < 50 and tostring(pin.order) or "?")
                    m.tip = pin.name .. (pin.tips and ("\n- " .. table.concat(pin.tips, "\n- ")) or "")
                    if dead then
                        m.fill:SetVertexColor(0.35, 0.35, 0.35)
                    elseif not nextFound then
                        nextFound = true
                        m.fill:SetVertexColor(0.85, 0.6, 0)
                    else
                        m.fill:SetVertexColor(0.1, 0.45, 0.85)
                    end
                    m:Show()
                end
            end
            if not pins then
            -- 0. A gathering loop: the whole line round the zone. The stretch
            -- ahead of you is gold, so you can see which way it goes; the
            -- rest is blue.
            local lg = WF.guide
            local lw = lg and lg.loop and WF.step and WF.step.t == "farm" and not WF.db.free and WF:LoopData(lg)
            stats.loop = lw and #lw or 0
            if lw then
                local li = WF.loopInfo
                local at = li and li.key == lg.key and li.at
                -- Corners closer than a few pixels on this map are merged, so
                -- a zone map draws a hundred-odd lines, not hundreds.
                local n = #lw
                local minGap = (5 / cs) ^ 2
                local a, x1, y1 = lw[1], toOpen(lw.map, lw[1].x / 100, lw[1].y / 100)
                for i = 2, n + 1 do
                    local b = lw[(i - 1) % n + 1]
                    local x2, y2 = toOpen(lw.map, b.x / 100, b.y / 100)
                    if x1 and x2 then
                        if i == n + 1 or ((x2 - x1) * w) ^ 2 + ((y2 - y1) * h) ^ 2 >= minGap then
                            local ahead = at and ((a.s - at) % lw.total < 500 or (at - a.s) % lw.total < (b.s - a.s) % lw.total)
                            if ahead then
                                seg(x1, y1, x2, y2, 1, 0.82, 0, 0.95, thick)
                            else
                                seg(x1, y1, x2, y2, 0.45, 0.8, 1, 0.8, thick * 0.8)
                            end
                            a, x1, y1 = b, x2, y2
                        end
                    else
                        a, x1, y1 = b, x2, y2
                    end
                end
            end
            -- 1. The leg you are on: you, any checkpoints, the target.
            local pp = C_Map.GetPlayerMapPosition(open, "player")
            local route = WF:Route()
            stats.player, stats.route = pp ~= nil, route and #route or 0
            if route and pp then
                local px, py = pp:GetXY()
                for _, pt in ipairs(route) do
                    local tx, ty = toOpen(pt[1], pt[2], pt[3])
                    if not tx then break end
                    seg(px, py, tx, ty, 1, 0.82, 0, 0.85, thick)
                    px, py = tx, ty
                end
            end

            -- 2. The stops after it, numbered in order. Stops that would
            -- overlap on screen share one marker ("3-5") whose tooltip lists
            -- each of them, so numbers never sit on top of each other.
            local g, idx = WF.guide, WF.stepIndex
            if g and idx and not WF.db.free then
                local clusters, count, lastPlace, lastCluster = {}, 0, nil, nil
                local reach = (26 / cs) ^ 2 -- markers closer than 26 screen pixels merge
                for i = idx, #g.steps do
                    local st = g.steps[i]
                    if st.zone and st.x and st.t ~= "farm" and WF:StepVisible(st) and (i == idx or not WF:IsDone(g, i)) then
                        local stepMap = WF:ZoneID(st.zone)
                        if stepMap then
                            -- Several steps at one NPC count as a single stop.
                            local place = st.zone .. ":" .. st.x .. ":" .. st.y
                            local newStop = place ~= lastPlace
                            if newStop then count = count + 1 end
                            lastPlace = place
                            local x, y = toOpen(stepMap, st.x / 100, st.y / 100)
                            local cl
                            if x then
                                for _, c2 in ipairs(clusters) do
                                    if ((c2.x - x) * w) ^ 2 + ((c2.y - y) * h) ^ 2 < reach then cl = c2 break end
                                end
                                if not cl then
                                    cl = { x = x, y = y, nums = {}, tips = {} }
                                    clusters[#clusters + 1] = cl
                                end
                                if newStop then cl.nums[#cl.nums + 1] = count end
                                cl.tips[#cl.tips + 1] = count .. ". " .. (st.text or st.name or "")
                                if lastCluster and lastCluster ~= cl then
                                    seg(lastCluster.x, lastCluster.y, cl.x, cl.y, 0.45, 0.8, 1, 0.6, thick * 0.6)
                                end
                            end
                            lastCluster = cl
                        end
                    end
                    if count >= MAX_STOPS then break end
                end
                for _, cl in ipairs(clusters) do
                    usedM = usedM + 1
                    local m = marker(usedM)
                    local nums = cl.nums
                    local label
                    if #nums <= 1 then
                        label = tostring(nums[1] or "")
                    elseif nums[#nums] - nums[1] == #nums - 1 then
                        label = nums[1] .. "-" .. nums[#nums]
                    else
                        label = nums[1] .. "+"
                    end
                    m:SetSize(#label > 1 and (14 + #label * 7) or 22, 22)
                    m:SetScale(1 / cs)
                    m:ClearAllPoints()
                    m:SetPoint("CENTER", canvas, "TOPLEFT", cl.x * w * cs, -cl.y * h * cs)
                    m.num:SetText(label)
                    m.tip = table.concat(cl.tips, "\n")
                    if nums[1] == 1 then
                        m.fill:SetVertexColor(0.85, 0.6, 0)
                    else
                        m.fill:SetVertexColor(0.1, 0.45, 0.85)
                    end
                    m:Show()
                end
            end
            end -- not a dungeon map
        end
        for i = usedL + 1, #lines do lines[i]:Hide() end
        for i = usedM + 1, #markers do markers[i]:Hide() end
        stats.lines, stats.markers = usedL, usedM
        stats.level, stats.canvasLevel, stats.visible = holder:GetFrameLevel(), canvas:GetFrameLevel(), holder:IsVisible()
    end))
    return true
end

---------------------------------------------------------------------------
-- Export box for the recorder log (select all, copy, paste to Claude).
---------------------------------------------------------------------------

function WF:ShowExport()
    local f = self.exportFrame
    if not f then
        f = CreateFrame("Frame", "WayfarerExport", UIParent, "BackdropTemplate")
        self.exportFrame = f
        f:SetSize(520, 320)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        if f.SetBackdrop then
            f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
            f:SetBackdropColor(0, 0, 0, 0.9)
        end
        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 10, -10)
        scroll:SetPoint("BOTTOMRIGHT", -30, 40)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetFontObject(ChatFontNormal)
        box:SetWidth(470)
        box:SetAutoFocus(true)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(box)
        f.box = box
        local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        close:SetSize(90, 22)
        close:SetPoint("BOTTOM", 0, 10)
        close:SetText("Close")
        close:SetScript("OnClick", function() f:Hide() end)
    end
    local text = table.concat(self.db.log, "\n")
    f.box:SetText(text ~= "" and text or "Nothing recorded yet.")
    f.box:HighlightText()
    f:Show()
end

---------------------------------------------------------------------------
-- Flight map: an arrow over the flight master to fly to.
-- The landing the route chose (WF:Travel) if there is one; otherwise the
-- flight master nearest the step you are heading for, when flying there
-- saves real ground. Works with the classic flight map (TaxiButtonN) and the
-- newer one (FlightMapFrame pins); either way the destination is also said
-- in chat, in case the pin cannot be found.
---------------------------------------------------------------------------
local taxiMark, taxiSaid

local taxiWhy
local function taxiDest()
    local map = (GetTaxiMapID and try(GetTaxiMapID)) or (C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
    local nodes = map and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and try(C_TaxiMap.GetAllTaxiNodes, map)
    if type(nodes) ~= "table" then taxiWhy = "no flight nodes for map " .. tostring(map) return nil end
    taxiWhy = "map " .. tostring(map) .. ", " .. #nodes .. " nodes"
    local route = WF:Route()
    local goal = route and route[#route]
    if not goal then taxiWhy = taxiWhy .. "; no step to head for" return nil end
    local gc, gn, gw = WF:ToWorld(goal[1], goal[2], goal[3])
    local land = WF.travel and WF.travel.land
    local tc, tn, tw = gc, gn, gw
    if land and land.c then tc, tn, tw = land.c, land.n, land.w end
    if not tc then return nil end
    local states = Enum and Enum.FlightPathState
    local current = states and states.Current or 0
    local unreachable = states and states.Unreachable or 2
    local best, bestD
    for _, node in ipairs(nodes) do
        if node.state ~= current and node.state ~= unreachable and node.position then
            local x, y = node.position:GetXY()
            local c, n, w = WF:ToWorld(map, x, y)
            if c == tc then
                local d = sqrt((n - tn) ^ 2 + (w - tw) ^ 2)
                if not bestD or d < bestD then best, bestD = node, d end
            end
        end
    end
    if not best then taxiWhy = taxiWhy .. "; no reachable flight master on the goal's continent" return nil end
    taxiWhy = taxiWhy .. "; best " .. tostring(best.name) .. " (" .. math.floor(bestD) .. " yd from the goal)"
    -- No landing chosen by the route: only worth it if it gets you much closer.
    if not (land and land.c) then
        local pc, pn, pw = WF:PlayerWorld()
        if not pc or pc ~= tc then return nil end
        local walk = sqrt((pn - tn) ^ 2 + (pw - tw) ^ 2)
        if bestD > walk * 0.6 or walk - bestD < 400 then taxiWhy = taxiWhy .. "; walking is as good" return nil end
    end
    return best
end

local function taxiPin(node)
    if FlightMapFrame and FlightMapFrame:IsShown() and FlightMapFrame.EnumeratePinsByTemplate then
        local ok, it = pcall(FlightMapFrame.EnumeratePinsByTemplate, FlightMapFrame, "FlightMap_FlightPointPinTemplate")
        if ok and it then
            for pin in it do
                local d = pin.taxiNodeData
                if d and (d.nodeID == node.nodeID or (d.slotIndex and d.slotIndex == node.slotIndex)) then return pin end
            end
        end
    end
    local b = node.slotIndex and _G["TaxiButton" .. node.slotIndex]
    if b and b:IsVisible() then return b end
    taxiWhy = taxiWhy .. "; no pin found (FlightMapFrame " .. tostring(FlightMapFrame and FlightMapFrame:IsShown())
        .. ", TaxiFrame " .. tostring(TaxiFrame and TaxiFrame:IsShown()) .. ", slot " .. tostring(node.slotIndex) .. ")"
    return nil
end

local function markFrame()
    if taxiMark then return taxiMark end
    local m = CreateFrame("Frame", nil, UIParent)
    m:SetSize(40, 40)
    m:SetFrameStrata("TOOLTIP")
    m.tex = m:CreateTexture(nil, "ARTWORK")
    m.tex:SetAllPoints()
    m.tex:SetTexture(ARROW_TEX)
    m.ball = m:CreateTexture(nil, "OVERLAY")
    m.shadow = m:CreateTexture(nil, "BORDER")
    m.label = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    m.label:SetPoint("BOTTOM", m, "TOP", 0, 0)
    m:SetScript("OnUpdate", function(self)
        if not (self.pin and self.pin:IsVisible()) then self:Hide() return end
        local bob = math.abs(math.sin(GetTime() * 5)) * 6
        self:ClearAllPoints()
        self:SetPoint("BOTTOM", self.pin, "TOP", 0, 2 + bob)
    end)
    m:Hide()
    taxiMark = m
    return m
end

function WF:TaxiPointer(open)
    if not open then
        if taxiMark then taxiMark:Hide() end
        return
    end
    taxiSaid = nil
    local tries = 0
    local function note(failed)
        if self.db then self.db.taxiNote = date("%m-%d %H:%M:%S") .. " " .. tostring(taxiWhy) end
        -- Say it in chat too: on a device whose saved files can't be read,
        -- this is the only way to see why there was no arrow.
        if failed then self:Print("No flight suggested: " .. tostring(taxiWhy) .. ".") end
    end
    local function place()
        tries = tries + 1
        local node = taxiDest()
        if not node then note(true) return end
        if not taxiSaid then
            taxiSaid = true
            self:Print("Fly to " .. tostring(node.name) .. ".")
        end
        local pin = taxiPin(node)
        if not pin then
            if tries < 5 and C_Timer then C_Timer.After(0.2, place) else note(true) end
            return
        end
        local m = markFrame()
        m.pin = pin
        drawArrow(m, pi, 0.3, 1, 0.3)   -- pointing down at the flight master
        m.label:SetText("Fly here")
        m:ClearAllPoints()
        m:SetPoint("BOTTOM", pin, "TOP", 0, 2)
        m:Show()
        taxiWhy = taxiWhy .. "; arrow shown"
        note()
    end
    if C_Timer then C_Timer.After(0.1, place) else place() end
end
