-- Dun Morogh, chapter 2: Kharanos, the Grizzled Den and the west (about 6-9).
-- Quest IDs and NPC positions are from Forever quest databases and a
-- published Forever route (Nov 2026). Positions are to one decimal, so
-- about 5 yards; kill and collect areas are approximate centres.
-- Left out on purpose, to avoid long back-and-forth runs: Bitter Rivals /
-- Return to Marleth, The Perfect Stout and the stout chain, and Tundra
-- MacGrann's Stolen Stash (guarded by an elite).
-- No cave checkpoints for the Grizzled Den yet: it branches, and there is no
-- recorded walk to confirm a route against.
local _, WF = ...
local Z = "Dun Morogh"

local function S(t, q, name, text, x, y, extra)
    local step = { t = t, q = q, name = name, text = text, zone = Z, x = x, y = y }
    if extra then for k, v in pairs(extra) do step[k] = v end end
    return step
end

WF:AddGuide({
    key = "A-Dwarf-02",
    faction = "Alliance",
    races = { Dwarf = true, Gnome = true },
    levels = { 5, 10 },
    title = "Kharanos",
    steps = {
        -- Kharanos
        S("accept", 96608, "The Great Outdoors", "Talk to Eric Brighthammer", 46.6, 53.9),
        S("do", 96608, "The Great Outdoors", "Light a Basic Campfire beside Eric", 46.7, 53.8),
        S("turnin", 96608, "The Great Outdoors", "Talk to Eric Brighthammer", 46.6, 53.9),
        S("accept", 98322, "Secure the Mountain", "Talk to Senir Whitebeard", 46.7, 53.8),
        S("note", nil, "Click Skip when done", "Set your hearthstone at Innkeeper Belm in the distillery", 47.4, 52.5),
        S("accept", 99158, "Dawn in the Mountains", "Talk to Maxan Anvol in the distillery", 47.3, 52.2),
        S("note", nil, "Click Skip when done", "Train at Ingrid Dunwald, Shaman trainer", 47.6, 52.0, { class = "SHAMAN" }),
        S("accept", 400, "Tools for Steelgrill", "Talk to Tharek Blackstone", 46.0, 51.7),
        S("accept", 98321, "Flintfire's Shipment", "Talk to Tognus Flintfire", 45.3, 51.9),
        -- Steelgrill's Depot
        S("turnin", 400, "Tools for Steelgrill", "Talk to Beldin Steelgrill at the depot", 50.4, 49.1),
        S("accept", 317, "Stocking Jetsteam", "Talk to Pilot Bellowfiz", 49.43, 48.41),
        S("accept", 313, "The Grizzled Den", "Talk to Pilot Stonegear", 49.6, 48.6),
        S("accept", 5541, "Ammo for Rumbleshot", "Talk to Loslor Rudge", 50.1, 49.4),
        -- South-west of Kharanos
        S("do", 5541, "Ammo for Rumbleshot", "Pick up Rumbleshot's ammo crate", 44.1, 56.9),
        S("turnin", 98322, "Secure the Mountain", "Talk to Mountaineer Gretchen", 44.1, 57.1),
        S("accept", 98319, "Secure the Mountain", "Talk to Mountaineer Gretchen", 44.1, 57.1),
        S("do", 317, "Stocking Jetsteam", "Kill boars and bears in the snow fields south of the den", 43.0, 56.0, { area = "den" }),
        S("turnin", 5541, "Ammo for Rumbleshot", "Talk to Hegnar Rumbleshot", 40.7, 65.1),
        -- The Grizzled Den
        S("do", 98319, "Secure the Mountain", "Find Mountaineer Cornelius in the Grizzled Den", 43.0, 49.6, { area = "den" }),
        S("do", 313, "The Grizzled Den", "Kill wendigos for their manes", 41.5, 49.4, { area = "den" }),
        S("do", 98321, "Flintfire's Shipment", "Collect Flintfire's Shipment", 42.3, 47.5, { area = "den" }),
        S("turnin", 98319, "Secure the Mountain", "Talk to Mountaineer Gretchen", 44.1, 57.1),
        S("accept", 98323, "Secure the Mountain", "Talk to Mountaineer Gretchen", 44.1, 57.1),
        -- Hand-ins around Kharanos
        S("turnin", 98323, "Secure the Mountain", "Talk to Senir Whitebeard", 46.7, 53.8),
        S("accept", 287, "Frostmane Hold", "Talk to Senir Whitebeard", 46.7, 53.8),
        S("turnin", 98321, "Flintfire's Shipment", "Talk to Tognus Flintfire", 45.3, 51.9),
        S("accept", 412, "Operation Recombobulation", "Talk to Razzle Sprysprocket", 45.9, 49.4),
        S("turnin", 317, "Stocking Jetsteam", "Talk to Pilot Bellowfiz", 49.43, 48.41),
        S("accept", 318, "Evershine", "Talk to Pilot Bellowfiz", 49.43, 48.41),
        S("turnin", 313, "The Grizzled Den", "Talk to Pilot Stonegear", 49.6, 48.6),
        -- West: Brewnall Village
        S("turnin", 318, "Evershine", "Take the road west to Rejold Barleybrew in Brewnall Village", 30.19, 45.73),
        S("accept", 319, "A Favor for Evershine", "Talk to Rejold Barleybrew", 30.19, 45.73),
        S("accept", 98326, "Frosthowl", "Talk to Gretta Ganter", 31.5, 44.6),
        S("do", 98326, "Frosthowl", "Take the Sack of Fish from Frosthowl, deep in the Grizzled Den", 39.3, 48.8),
        S("turnin", 98326, "Frosthowl", "Return to Gretta Ganter", 31.5, 44.6),
        -- Far west
        S("do", 319, "A Favor for Evershine", "Kill bears, elder boars and snow leopards west of Brewnall", 26.5, 46.0, { area = "west" }),
        S("do", 412, "Operation Recombobulation", "Kill leper gnomes outside Gnomeregan for cogs and gears", 25.9, 40.4, { area = "west" }),
        S("do", 287, "Frostmane Hold", "Clear headhunters and scout Frostmane Hold", 23.6, 51.8, { area = "west" }),
        S("turnin", 319, "A Favor for Evershine", "Return to Rejold Barleybrew", 30.19, 45.73),
        S("accept", 320, "Return to Bellowfiz", "Talk to Rejold Barleybrew", 30.19, 45.73),
        -- Back to Kharanos
        S("turnin", 287, "Frostmane Hold", "Return to Senir Whitebeard in Kharanos", 46.7, 53.8),
        S("accept", 291, "The Reports", "Talk to Senir Whitebeard", 46.7, 53.8),
        S("turnin", 412, "Operation Recombobulation", "Talk to Razzle Sprysprocket", 45.9, 49.4),
        S("turnin", 320, "Return to Bellowfiz", "Talk to Pilot Bellowfiz", 49.43, 48.41),
    },
})
