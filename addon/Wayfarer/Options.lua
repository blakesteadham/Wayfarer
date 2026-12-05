-- Wayfarer: the settings window. Open it with /wf or the gear on the guide
-- window. Everything that used to need a typed command is here, and the
-- guide list is where dungeon and profession guides will be chosen later.
local _, WF = ...

local W, PAD = 430, 16

local function label(parent, text, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetText(text)
    fs:SetJustifyH("LEFT")
    return fs
end

local function button(parent, text, width, onClick, tip)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    if tip then
        b:SetScript("OnEnter", function(s)
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return b
end

-- A tick box bound to one saved setting. invert = the box shows the opposite
-- of the stored value.
local function checkbox(parent, text, key, tip, onChange)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb.caption = label(parent, text)
    cb.caption:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.key = key
    cb:SetScript("OnClick", function(s)
        WF.db[key] = s:GetChecked() and true or false
        if onChange then onChange() end
        WF:Refresh()
    end)
    if tip then
        cb:SetScript("OnEnter", function(s)
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return cb
end

function WF:BuildOptions()
    if self.options then return self.options end
    local f = CreateFrame("Frame", "WayfarerOptions", UIParent, "BackdropTemplate")
    self.options = f
    f:SetSize(W, 560)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        f:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
        f:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
    end
    tinsert(UISpecialFrames, "WayfarerOptions") -- Escape closes it
    f:Hide()

    local title = label(f, "Wayfarer", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", PAD, -PAD)
    f.version = label(f, "", "GameFontDisableSmall")
    f.version:SetPoint("LEFT", title, "RIGHT", 8, -1)
    local close = button(f, "Close", 60, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -PAD, -PAD + 4)

    local y = -PAD - 34
    local function header(text)
        local h = label(f, text, "GameFontNormal")
        h:SetPoint("TOPLEFT", PAD, y)
        y = y - 22
    end
    local boxes = {}
    local function check(text, key, tip, onChange)
        local cb = checkbox(f, text, key, tip, onChange)
        cb:SetPoint("TOPLEFT", PAD, y)
        boxes[#boxes + 1] = cb
        y = y - 24
    end

    header("Route")
    f.status = label(f, "", "GameFontHighlightSmall")
    f.status:SetPoint("TOPLEFT", PAD, y)
    f.status:SetWidth(W - PAD * 2)
    f.status:SetWordWrap(true)
    f.status:SetHeight(40)
    f.status:SetJustifyV("TOP")
    y = y - 48
    local re = button(f, "Re-evaluate my route", 170, function()
        WF:Reevaluate()
        WF:RefreshOptions()
    end, "Work out again what is still worth doing: drops finished, grey and wrong-class quests, sets aside ones you cannot take yet, and folds in quests already in your log.")
    re:SetPoint("TOPLEFT", PAD, y)
    local rs = button(f, "Un-skip all steps", 150, function()
        wipe(WF.manual)
        WF:Reevaluate(true)
        WF:RefreshOptions()
    end, "Bring back every step you skipped by hand on this character.")
    rs:SetPoint("LEFT", re, "RIGHT", 8, 0)
    y = y - 34

    header("Behaviour")
    check("Accept and hand in quests automatically", "auto", "Hold Shift while talking to an NPC to do it by hand that once.")
    check("Fold in quests already in my log", "looseEnds",
        "Quests you carry that the route does not cover, and that are in the zone you are in, become a short chapter of their own.",
        function() WF:Reevaluate(true) end)
    check("Use the plan written just for this character", "personal",
        "Off: ignore the hand-written plan for this character and follow the general guides for your level.",
        function() WF:Reevaluate(true) end)
    check("Show plain instructions under each step", "hints",
        "What the quest asks, in the game's own words, and whether the item it gave you is in your bags.",
        function() if WF.UpdateText then WF:UpdateText() end end)
    check("I have a group: include elite quests", "groupQuests",
        "Elite quests are group quests. Off: the route does not pick them up, and one you carry is left alone until it is "
            .. "ready to hand in. On: they join the route in guide order, marked on every step; press Skip to pass on one.",
        function()
            WF:Reevaluate(true)
            WF:Print(WF.db.groupQuests and "Elite quests are part of the route now, in guide order. Press Skip on any you want to pass on."
                or "Elite quests are left out of the route.")
        end)
    check("Leave out quests that are grey to me", "skipGrey", "Quests too far below your level are not offered by the route.",
        function() WF:Reevaluate(true) end)
    check("Follow my tracked quest instead of the route", "free", "Free mode: the arrow points at the quest you are tracking.")

    header("Display")
    check("Show the route on the world map", "mapLine")
    check("Show the dotted trail on the minimap", "miniLine")
    check("Lock the guide window in place", "locked")
    local al = label(f, "")
    al:SetPoint("TOPLEFT", PAD + 4, y - 4)
    f.arriveLabel = al
    local minus = button(f, "-", 24, function()
        WF.db.arrive = math.max(1, (WF.db.arrive or 3) - 1)
        WF.db.arriveSet = true
        WF:RefreshOptions()
    end)
    minus:SetPoint("TOPLEFT", PAD + 250, y)
    local plus = button(f, "+", 24, function()
        WF.db.arrive = math.min(15, (WF.db.arrive or 3) + 1)
        WF.db.arriveSet = true
        WF:RefreshOptions()
    end)
    plus:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    y = y - 30

    header("Troubleshooting")
    check("Record my walks and quest pickups", "record", "Used to correct positions and add checkpoints from where you actually go.")
    check("Experimental: route along ground I have walked", "pathing")
    local dbg = button(f, "Save a debug report", 170, function() WF:Debug() end,
        "Saves a report for Claude to read and reloads your interface so it is written to disk.")
    dbg:SetPoint("TOPLEFT", PAD, y - 4)
    local show = button(f, "Hide guide window", 150, function()
        if WF.frame then WF.frame:SetShown(not WF.frame:IsShown()) end
        WF:RefreshOptions()
    end, "Hides or brings back the small guide window with the arrow.")
    f.showBtn = show
    show:SetPoint("LEFT", dbg, "RIGHT", 8, 0)
    y = y - 42

    -- Last, because its length changes: the window is sized to fit it.
    header("Guides")
    local pick = button(f, "Choose a chapter...", 170, function() WF:TogglePicker() end,
        "Put yourself on any chapter: to go back for something you missed, or to quest somewhere else.")
    pick:SetPoint("TOPLEFT", PAD, y)
    f.autoBtn = button(f, "Automatic route", 150, function() WF:PinChapter(nil) end,
        "Let go of the chapter you chose and follow the route worked out from your level.")
    f.autoBtn:SetPoint("LEFT", pick, "RIGHT", 8, 0)
    y = y - 30
    f.guides = label(f, "", "GameFontHighlightSmall")
    f.guides:SetPoint("TOPLEFT", PAD, y)
    f.guides:SetWidth(W - PAD * 2)
    f.guides:SetWordWrap(true)
    f.guides:SetSpacing(3)
    f.guidesTop = -y

    f.boxes = boxes
    return f
end

function WF:RefreshOptions()
    local f = self.options
    if not f or not f:IsShown() then return end
    for _, cb in ipairs(f.boxes) do
        local v = self.db[cb.key]
        if cb.key == "personal" then v = v ~= false end -- on unless turned off
        cb:SetChecked(v and true or false)
    end
    f.arriveLabel:SetText("Arrival distance: " .. (self.db.arrive or 3) .. " yards")
    f.version:SetText("v" .. (self.version or ""))
    f.showBtn:SetText((self.frame and self.frame:IsShown()) and "Hide guide window" or "Show guide window")
    if self.step and self.guide then
        f.status:SetText(string.format("%s, step %d of %d:\n%s", self.guide.title or "", self.stepIndex, #self.guide.steps,
            self.step.text or self.step.name or ""))
    else
        f.status:SetText("No step right now. Either the written route is finished for this character or free mode is on.")
    end
    -- With every zone in play the list is long: show the chapter you are on
    -- and the next few. The full list is in the chapter picker.
    local lines, chapters = {}, self.chapters or {}
    local at = 1
    for i, g in ipairs(chapters) do
        if g == self.guide and self.step then at = i end
    end
    local last = math.min(#chapters, at + 3)
    for i = at, last do
        local g = chapters[i]
        local mark = (g == self.guide and self.step) and "|cffffd100> " or "|cffaaaaaa   "
        lines[#lines + 1] = mark .. (g.title or g.key) .. (g.pinned and "  (chosen by you)" or "") .. "|r"
    end
    if last < #chapters then lines[#lines + 1] = "|cff777777and " .. (#chapters - last) .. " more after these|r" end
    if #lines == 0 then lines[1] = "|cffaaaaaaNo leveling chapter is written for this character yet.|r" end
    lines[#lines + 1] = "|cff777777Dungeon and profession guides will be chosen here too.|r"
    f.autoBtn:SetEnabled(self.char and self.char.pin ~= nil or false)
    self:RefreshPicker()
    f.guides:SetText(table.concat(lines, "\n"))
    f:SetHeight(f.guidesTop + f.guides:GetStringHeight() + PAD)
end

---------------------------------------------------------------------------
-- Chapter picker: every chapter for your faction, in route order. Click one
-- to be put on it.
---------------------------------------------------------------------------

local ROW = 18

function WF:BuildPicker()
    if self.picker then return self.picker end
    local o = self:BuildOptions()
    local f = CreateFrame("Frame", "WayfarerPicker", o, "BackdropTemplate")
    self.picker = f
    f:SetSize(340, 440)
    f:SetPoint("TOPLEFT", o, "TOPRIGHT", 6, 0)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        f:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
        f:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
    end
    f:Hide()
    local title = label(f, "Choose a chapter", "GameFontNormal")
    title:SetPoint("TOPLEFT", PAD, -PAD)
    local close = button(f, "Close", 60, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -PAD, -PAD + 4)
    f.hint = label(f, "", "GameFontDisableSmall")
    f.hint:SetPoint("TOPLEFT", PAD, -PAD - 20)
    f.hint:SetWidth(340 - PAD * 2)
    f.hint:SetWordWrap(true)
    f.hint:SetText("Gold is where you are. Grey ones are below your level: the route skips them, but you can still choose one.")

    local scroll = CreateFrame("ScrollFrame", "WayfarerPickerScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", PAD - 4, -PAD - 52)
    scroll:SetPoint("BOTTOMRIGHT", -PAD - 22, PAD)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(340 - PAD * 2 - 22, ROW)
    scroll:SetScrollChild(content)
    f.scroll, f.content, f.rows = scroll, content, {}
    return f
end

function WF:RefreshPicker()
    local f = self.picker
    if not f or not f:IsShown() then return end
    local all = self:AllChapters()
    local inPlay = {}
    for _, g in ipairs(self.chapters or {}) do inPlay[g] = true end
    local lvl = UnitLevel("player")
    for i, g in ipairs(all) do
        local row = f.rows[i]
        if not row then
            row = CreateFrame("Button", nil, f.content)
            row:SetSize(f.content:GetWidth(), ROW)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetPoint("LEFT", 4, 0)
            row.text:SetPoint("RIGHT", -4, 0)
            row.text:SetJustifyH("LEFT")
            row.text:SetWordWrap(false)
            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.12)
            row:SetScript("OnClick", function(r)
                if r.key then WF:PinChapter(r.key) end
            end)
            f.rows[i] = row
        end
        row.key = g.key
        local title = g.title or g.key
        if g.levels and not g.gen then title = title .. " (" .. g.levels[1] .. "-" .. g.levels[2] .. ")" end
        local color = "|cffdddddd"
        if g == self.guide and self.step then
            color = "|cffffd100"
        elseif not inPlay[g] then
            color = (g.levels and g.levels[2] < lvl) and "|cff777777" or "|cff9aa7b5"
        end
        row.text:SetText(color .. (g.pinned and "* " or "") .. title .. "|r")
        row:Show()
    end
    for i = #all + 1, #f.rows do f.rows[i]:Hide() end
    f.content:SetHeight(math.max(ROW, #all * ROW))
end

function WF:TogglePicker()
    local f = self:BuildPicker()
    f:SetShown(not f:IsShown())
    self:RefreshPicker()
end

function WF:ToggleOptions()
    local f = self:BuildOptions()
    f:SetShown(not f:IsShown())
    self:RefreshOptions()
end
