-- Dwarf and Gnome start: Coldridge Valley, then through the tunnel to Kharanos.
-- Quest IDs, required levels and NPC positions are taken from Forever quest
-- databases (Nov 2026). Kill and collect areas are approximate centres.
-- Coordinates are Dun Morogh map coordinates.
-- Steps that share an "area" tag are worked together: while one is on
-- screen, the others' objectives are listed under "While you're here".
local _, WF = ...
local Z = "Dun Morogh"

local function S(t, q, name, text, x, y, extra)
    local step = { t = t, q = q, name = name, text = text, zone = Z, x = x, y = y }
    if extra then for k, v in pairs(extra) do step[k] = v end end
    return step
end

-- Anvilmar hall, traced from two recorded walks (one out, one in to the
-- back). Node 1 is the doorway; the line runs up the entrance passage, round
-- the west side of the hall past Felix and Grund (node 3), and round to the
-- trainers at the back (node 5).
WF:AddChain({
    id = "anvilmar", zone = Z,
    -- Outline: the round hall, then the narrow entrance passage. Kept tight
    -- so the ground outside beside the door does not count as indoors.
    boxes = { { 28.15, 65.7, 29.45, 68.6 }, { 28.55, 68.6, 29.05, 69.85 } },
    nodes = {
        { 28.82, 69.90, r = 10 }, { 28.78, 68.84, r = 8 }, { 28.52, 67.60, r = 8 },
        { 28.81, 66.81, r = 8 }, { 29.06, 66.55, r = 8 },
    },
    enter = "Go in through the Anvilmar entrance", follow = "Follow the hall round",
    leave = "Head out of Anvilmar", out = "Head back toward the entrance",
})

-- Frostmane troll cave, mouth to Grik'nir's room. The first four nodes are
-- confirmed against a recorded walk through the cave (within a few yards of
-- a community-contributed route); the last is from that route alone.
WF:AddChain({
    id = "trollcave", zone = Z,
    nodes = { { 26.86, 80.05, r = 12 }, { 27.25, 80.91 }, { 29.07, 78.82 }, { 30.18, 79.27 }, { 30.40, 80.18 } },
    enter = "Enter the troll cave", follow = "Follow the cave",
    leave = "Leave the troll cave", out = "Head back out of the cave",
})

-- at = the chain node nearest the NPC: 3 by Felix and Grund, 5 at the back.
local function IN(at, extra)
    local t = { inside = "anvilmar", at = at }
    if extra then for k, v in pairs(extra) do t[k] = v end end
    return t
end

local SHAMAN = { class = "SHAMAN" }
local SHAMAN4 = { class = "SHAMAN", minLevel = 4 }

WF:AddGuide({
    key = "A-Dwarf-01",
    faction = "Alliance",
    races = { Dwarf = true, Gnome = true },
    levels = { 1, 6 },
    title = "Coldridge Valley",
    steps = {
        -- Anvilmar, level 1-2
        S("accept", 179, "Dwarven Outfitters", "Talk to Sten Stoutarm", 29.93, 71.20),
        S("do", 179, "Dwarven Outfitters", "Kill Ragged Young Wolves for meat", 28.3, 74.8),
        S("turnin", 179, "Dwarven Outfitters", "Talk to Sten Stoutarm", 29.93, 71.20),
        S("accept", 233, "Coldridge Valley Mail Delivery", "Talk to Sten Stoutarm", 29.93, 71.20),
        S("accept", 98581, "Archaic Rune", "Talk to Sten Stoutarm", 29.93, 71.20, SHAMAN),
        S("accept", 170, "A New Threat", "Talk to Balir Frosthammer", 29.71, 71.25),
        S("turnin", 98581, "Archaic Rune", "Talk to Teo Hammerstorm, Shaman trainer", 28.79, 66.18, IN(5, SHAMAN)),
        { t = "note", text = "Take your class letter to your trainer", name = "Click > when done", zone = Z,
            skipClass = { SHAMAN = true }, inside = "anvilmar", at = 3,
            byClass = {
                WARRIOR = { text = "Take your letter to Thran Khorman", x = 28.8, y = 67.2 },
                PALADIN = { text = "Take your letter to Bromos Grummner", x = 28.8, y = 68.3 },
                HUNTER = { text = "Take your letter to Thorgas Grimson", x = 29.2, y = 67.5 },
                ROGUE = { text = "Take your letter to Solm Hargrin", x = 28.4, y = 67.5 },
                PRIEST = { text = "Take your letter to Branstock Khalder", x = 28.6, y = 66.4, at = 5 },
                MAGE = { text = "Take your letter to Marryk Nurribit", x = 28.7, y = 66.4, at = 5 },
                WARLOCK = { text = "Take your letter to Alamar Grimm", x = 28.6, y = 66.1, at = 5 },
            } },
        -- West side of the valley
        S("do", 170, "A New Threat", "Kill Rockjaw Troggs and Burly Troggs", 23.7, 73.2),
        S("turnin", 233, "Coldridge Valley Mail Delivery", "Talk to Talin Keeneye", 22.60, 71.43),
        S("accept", 234, "Coldridge Valley Mail Delivery", "Talk to Talin Keeneye", 22.60, 71.43),
        S("accept", 183, "The Boar Hunter", "Talk to Talin Keeneye", 22.60, 71.43),
        S("do", 183, "The Boar Hunter", "Kill Small Crag Boars", 22.0, 70.9),
        S("turnin", 183, "The Boar Hunter", "Talk to Talin Keeneye", 22.60, 71.43),
        -- Grelin's camp and the trolls
        S("turnin", 234, "Coldridge Valley Mail Delivery", "Talk to Grelin Whitebeard", 25.08, 75.71),
        S("accept", 182, "The Troll Cave", "Talk to Grelin Whitebeard", 25.08, 75.71),
        S("do", 182, "The Troll Cave", "Kill Frostmane Troll Whelps", 26.4, 79.4, { area = "trolls" }),
        S("turnin", 182, "The Troll Cave", "Talk to Grelin Whitebeard", 25.08, 75.71),
        S("accept", 218, "The Stolen Journal", "Talk to Grelin Whitebeard", 25.08, 75.71),
        S("accept", 3364, "Scalding Mornbrew Delivery", "Talk to Nori Pridedrift (timed, go straight to Anvilmar)", 24.98, 75.96, { minLevel = 4 }),
        -- Back in Anvilmar around level 4: everything that needs level 3-4
        S("turnin", 3364, "Scalding Mornbrew Delivery", "Run to Durnan Furcutter", 28.77, 66.37, IN(5)),
        S("accept", 3365, "Bring Back the Mug", "Talk to Durnan Furcutter", 28.77, 66.37, IN(5, { minLevel = 4 })),
        S("accept", 94373, "Call of Earth", "Talk to Teo Hammerstorm", 28.79, 66.18, IN(5, SHAMAN4)),
        S("accept", 97277, "Grund and Gozwin", "Talk to Grund Drokda (free bag)", 28.67, 67.52, IN(3, { minLevel = 4 })),
        S("accept", 3361, "A Refugee's Quandary", "Talk to Felix Whindlebolt", 28.55, 67.64, IN(3, { minLevel = 3 })),
        S("turnin", 170, "A New Threat", "Talk to Balir Frosthammer", 29.71, 71.25),
        -- Second trip to the troll camps
        S("turnin", 3365, "Bring Back the Mug", "Talk to Nori Pridedrift", 24.98, 75.96),
        -- One step per item, swept west to east so you end up by the troll cave.
        S("do", 3361, "A Refugee's Quandary", "Pick up Felix's Box at the west troll camp", 20.9, 76.1, { obj = 1, objText = "Felix's Box", area = "trolls" }),
        S("do", 3361, "A Refugee's Quandary", "Pick up Felix's Chest at the south camp", 22.8, 80.0, { obj = 2, objText = "Felix's Chest", area = "trolls" }),
        S("do", 3361, "A Refugee's Quandary", "Pick up Felix's Bucket of Bolts outside the troll cave", 26.3, 79.3, { obj = 3, objText = "Felix's Bucket of Bolts", area = "trolls" }),
        S("do", 94373, "Call of Earth", "Kill Frostmane trolls for 2 bear pendants", 26.8, 79.9, { class = "SHAMAN", area = "trolls" }),
        S("do", 218, "The Stolen Journal", "Kill Grik'nir the Cold in the troll cave", 30.5, 80.2, { area = "trolls", inside = "trollcave" }),
        S("turnin", 218, "The Stolen Journal", "Talk to Grelin Whitebeard", 25.08, 75.71),
        S("accept", 282, "Senir's Observations", "Talk to Grelin Whitebeard", 25.08, 75.71),
        -- Anvilmar, then up to the camp and shrine in the hills (no confirmed route
        -- for the climb yet, so the arrow points straight at each objective)
        S("turnin", 94373, "Call of Earth", "Bring the pendants to Teo Hammerstorm", 28.79, 66.18, IN(5, SHAMAN)),
        S("accept", 94374, "Call of Earth", "Take the next part from Teo Hammerstorm", 28.79, 66.18, IN(5, SHAMAN4)),
        S("turnin", 3361, "A Refugee's Quandary", "Talk to Felix Whindlebolt", 28.55, 67.64, IN(3)),
        S("do", 97277, "Grund and Gozwin", "Grab Gozwin's log and kill the Snow Leopard Prowler", 27.37, 62.86),
        S("turnin", 94374, "Call of Earth", "Use the Earth Sapta, then talk to the Manifestation of Earth", 24.84, 61.86, SHAMAN),
        S("accept", 94375, "Call of Earth", "Talk to the Manifestation of Earth again", 24.84, 61.86, SHAMAN4),
        S("turnin", 97277, "Grund and Gozwin", "Return to Grund Drokda for your bag", 28.67, 67.52, IN(3)),
        S("turnin", 94375, "Call of Earth", "Return to Teo Hammerstorm for your Earth Totem", 28.79, 66.18, IN(5, SHAMAN)),
        -- Leave the valley
        S("turnin", 282, "Senir's Observations", "Talk to Mountaineer Thalos", 33.48, 71.84),
        S("accept", 420, "Senir's Observations", "Talk to Mountaineer Thalos", 33.48, 71.84),
        S("accept", nil, "The Adventurer", "Talk to Mountaineer Thalos", 33.48, 71.84, { key = "adventurer" }),
        S("accept", 2160, "Supplies to Tannok", "Talk to Hands Springsprocket", 33.85, 72.24),
        S("turnin", 420, "Senir's Observations", "Go through the tunnel to Senir Whitebeard in Kharanos", 46.73, 53.83),
        S("turnin", nil, "The Adventurer", "Talk to Eric Brighthammer", 46.7, 53.9, { key = "adventurer" }),
        S("turnin", 2160, "Supplies to Tannok", "Talk to Tannok Frosthammer", 47.22, 52.19),
    },
})
