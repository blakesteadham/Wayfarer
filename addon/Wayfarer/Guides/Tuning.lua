-- Route tuning for levels 35 to 60, applied on top of the generated guides.
-- Gen_Alliance.lua and Gen_Horde.lua are rebuilt by tools/route.py, so the
-- changes live here, where a rebuild does not wipe them. Each change says
-- why. When route.py learns the same rules, delete the matching lines here.
--
-- How it works:
--   ord(k, ek, kk)      moves a chapter to a new place in the route
--   cut(k, ids)         takes a quest's steps out of a chapter (indices stay
--                       the same, so skips you already made still line up)
--   add(k, steps)       adds steps at the end of a chapter (same)
--   drop(k)             removes a chapter from the route
--   new(g)              adds a chapter
-- A chapter whose steps are rebuilt gets a new key ending in "~21", so old
-- skips saved against the old step numbers do not land on the wrong step.
local _, WF = ...

local function S(t, q, az, x, y, text, objText, area)
    return { t = t, q = q, az = az, x = x, y = y, text = text, objText = objText, area = area }
end

local byKey = {}
for i, g in ipairs(WF.guides) do byKey[g.key] = g end

local function get(k)
    local g = byKey[k]
    -- A rebuild renamed or removed it: the tweak is skipped, nothing breaks.
    if not g then WF.tuningMissing = (WF.tuningMissing or 0) + 1 end
    return g
end

local function ord(k, ek, kk)
    local g = get(k)
    if g then g.ord = { EK = ek, K = kk or ek } end
end

local function retitle(k, text)
    local g = get(k)
    if g then g.title, g.titles = text, { EK = text, K = text } end
end

local function cut(k, ids)
    local g = get(k)
    if not g then return end
    local set = {}
    for _, id in ipairs(ids) do set[id] = true end
    for _, st in ipairs(g.steps) do
        if st.q and set[st.q] then st.cut = true end
    end
end

local function add(k, steps)
    local g = get(k)
    if not g then return end
    for _, st in ipairs(steps) do table.insert(g.steps, st) end
end

local function drop(k)
    for i = #WF.guides, 1, -1 do
        if WF.guides[i].key == k then table.remove(WF.guides, i) end
    end
    byKey[k] = nil
end

local function new(g)
    if byKey[g.key] then return end
    WF:AddGuide(g)
    byKey[g.key] = g
end

local function gate(name, lo, hi, area)
    return { t = "note", text = "Dungeon stop: " .. name .. " (levels " .. lo .. "-" .. hi
        .. "). \"Run it\" to pick up its quests, or Skip to pass on it.", name = name, gate = true, area = area }
end

local function run(name, text, area)
    return { t = "note", text = text, name = name, run = true, area = area }
end

local function after(q, text, area)
    return { t = "do", q = q, text = text, after = true, area = area }
end

local function handin(q, az, x, y, text)
    return { t = "turnin", q = q, az = az, x = x, y = y, text = text, after = true }
end

---------------------------------------------------------------------------
-- Alliance
---------------------------------------------------------------------------

-- Razorfen Downs sat between Stormwind and Hillsbrad, a round trip to the
-- Barrens in the middle of Eastern Kingdoms. It now follows Dustwallow, on
-- the same side of the sea. Its two Eastern Kingdoms pickups go, since the
-- route is in Kalimdor when it gets there.
ord("G-A-D-RazorfenDowns", 42.5, 42.5)
cut("G-A-D-RazorfenDowns", { 96773, 3636 })

-- Hillsbrad "short stop": one cloth-and-yeti-fur quest and a flight path the
-- earlier Hillsbrad chapter already teaches. Not worth the trip.
drop("G-A-267-34")

-- Drowned City (Forever, levels 35-42, off the west coast of Stranglethorn):
-- the route stood at Krazek in Booty Bay with Shady Saltseers and could not
-- finish it outside. It is now a proper dungeon stop after Stranglethorn.
cut("G-A-33-36", { 95789 })
-- Ancient Gurubashi Secrets is a Drowned City quest too, but it is picked up
-- in Alterac after the run would have happened. Leave it out.
cut("G-A-36-40", { 97130 })
new({
    key = "G-A-D-DrownedCity~21", gen = true, faction = "Alliance", levels = { 35, 42 }, cont = "D",
    ord = { EK = 50.5, K = 50.5 },
    dungeon = true,
    title = "Dungeon: The Drowned City: run it around level 40.5",
    titles = { EK = "Dungeon: The Drowned City: run it around level 40.5", K = "Dungeon: The Drowned City: run it around level 40.5" },
    from = 40.5, to = 41,
    steps = {
        gate("The Drowned City", 35, 42, "G-A-D-DrownedCity~21"),
        S("accept", 95789, 33, 26.95, 77.21, "In Stranglethorn Vale: talk to Krazek"),
        S("accept", 95791, 33, 26.95, 77.21, "In Stranglethorn Vale: talk to Krazek"),
        run("The Drowned City", "Find a group and run the Drowned City. The way in is off the west coast of "
            .. "Stranglethorn, north of Booty Bay. Click Skip when the run is over.", "G-A-D-DrownedCity~21"),
        after(95789, "Shady Saltseers: work on it inside the Drowned City.", "G-A-D-DrownedCity~21"),
        after(95791, "The Saltseer Captain: work on it inside the Drowned City.", "G-A-D-DrownedCity~21"),
        handin(95789, 33, 26.95, 77.21, "In Stranglethorn Vale: talk to Krazek"),
        handin(95791, 33, 26.95, 77.21, "In Stranglethorn Vale: talk to Krazek"),
    },
})
-- Krazek's Zul'Farrak breadcrumb, picked up while you are in Booty Bay
-- anyway instead of on a trip back from Kalimdor.
add("G-A-33-36", { S("accept", 2864, 33, 26.95, 77.21, "Talk to Krazek") })

-- Krol'dok came before the Riverglades chapter it sits in. Run it after.
-- Krol'dok Moulding drops inside and was never handed in.
ord("G-A-D-KroldokStronghold", 52.5, 52)
retitle("G-A-D-KroldokStronghold", "Dungeon: Krol'dok Stronghold: run it around level 43")
add("G-A-D-KroldokStronghold", {
    after(94980, "Krol'dok Moulding: starts from an item inside.", "G-A-D-KroldokStronghold"),
    handin(94980, 16591, 64.46, 82.03, "In Riverglades: talk to Alphonse Dumas"),
})

-- Zul'Farrak pickups sent you from Kalimdor back to Blasted Lands,
-- Stranglethorn, Alterac and Stormwind. Keep the Kalimdor ones.
-- Tabetha's Task is offered by mage trainers only, so the rest were sent to
-- Stormwind for nothing. The Witch Doctor's Head moves to the Alterac visit
-- that comes just before.
cut("G-A-D-ZulFarrak", { 2991, 2864, 96770, 2861 })
add("G-A-36-40", { S("accept", 96770, 36, 15.3, 73.93, "Talk to Archmage Lan'dalock") })

-- Sunken Temple, Blackrock Depths and Alcaz Prison close out Eastern
-- Kingdoms before the route crosses to Kalimdor for good. Blackrock Depths
-- sat between Feralas and Tanaris; Alcaz Prison sat between Stranglethorn
-- and the Hinterlands with nothing to do.
ord("G-A-D-SunkenTemple", 72, 71.7)
ord("G-A-D-BlackrockDepths", 72.2, 71.75)
retitle("G-A-D-BlackrockDepths", "Dungeon: Blackrock Depths: run it around level 51.5")
-- Dun Morogh, Blasted Lands and Tanaris pickups: all off the way. Ribbly
-- Screwspigot can be taken from Yuka without the Tanaris breadcrumb.
cut("G-A-D-BlackrockDepths", { 4126, 4128, 4324 })

-- Alcaz Prison (Forever, levels 48-55, Alcaz Island in Dustwallow): it had
-- no quests. The chain starts with Master Mathias Shaw in Stormwind, so it
-- comes right after the Eastern Kingdoms dungeons and takes the boat to
-- Theramore. Shaw Needs To Know (back to Stormwind) is left out.
drop("G-A-D-AlcazPrison")
new({
    key = "G-A-D-AlcazPrison~21", gen = true, faction = "Alliance", levels = { 48, 53 }, cont = "D",
    ord = { EK = 72.5, K = 71.8 },
    dungeon = true,
    title = "Dungeon: Alcaz Prison: run it around level 51.5",
    titles = { EK = "Dungeon: Alcaz Prison: run it around level 51.5", K = "Dungeon: Alcaz Prison: run it around level 51.5" },
    from = 51.5, to = 52,
    steps = {
        gate("Alcaz Prison", 48, 53, "G-A-D-AlcazPrison~21"),
        S("accept", 95194, 1519, 78.31, 70.74, "In Stormwind City: talk to Master Mathias Shaw"),
        S("turnin", 95194, 15, 66.21, 45.08, "In Dustwallow Marsh: talk to Sully McCleary"),
        S("accept", 95196, 15, 66.21, 45.08, "In Dustwallow Marsh: talk to Sully McCleary"),
        S("turnin", 95196, 15, 63.45, 42.33, "In Dustwallow Marsh: talk to Sully McCleary"),
        S("accept", 95198, 15, 63.45, 42.33, "In Dustwallow Marsh: talk to Sully McCleary"),
        S("turnin", 95198, 15, 63.45, 42.33, "In Dustwallow Marsh: talk to Sully McCleary"),
        S("accept", 95262, 15, 63.45, 42.33, "In Dustwallow Marsh: talk to Sully McCleary"),
        S("accept", 96381, 15, 63.45, 42.33, "In Dustwallow Marsh: talk to Sully McCleary"),
        run("Alcaz Prison", "Find a group and run Alcaz Prison, on Alcaz Island off the north-east coast of "
            .. "Dustwallow. Click Skip when the run is over. Quests you pick up inside: Somber News.", "G-A-D-AlcazPrison~21"),
        after(95262, "The Secret Prison: work on it inside Alcaz Prison.", "G-A-D-AlcazPrison~21"),
        after(96381, "A Bit of Wet Work: work on it inside Alcaz Prison.", "G-A-D-AlcazPrison~21"),
        after(95263, "Somber News: starts inside Alcaz Prison.", "G-A-D-AlcazPrison~21"),
        handin(96381, 15, 63.45, 42.33, "In Dustwallow Marsh: talk to Sully McCleary"),
        handin(95263, 15, 63.45, 42.33, "In Dustwallow Marsh: talk to Sully McCleary"),
    },
})

-- Blackmaw Hold (Forever, levels 55-60, Azshara): its quests were picked up
-- and then left standing at the quest giver. Run it after Darnassus, where
-- Get to the Roots of It is picked up.
new({
    key = "G-A-D-BlackmawHold~21", gen = true, faction = "Alliance", levels = { 55, 60 }, cont = "D",
    ord = { EK = 83.5, K = 83.5 },
    dungeon = true,
    title = "Dungeon: Blackmaw Hold: run it around level 57",
    titles = { EK = "Dungeon: Blackmaw Hold: run it around level 57", K = "Dungeon: Blackmaw Hold: run it around level 57" },
    from = 57, to = 57.5,
    steps = {
        gate("Blackmaw Hold", 55, 60, "G-A-D-BlackmawHold~21"),
        run("Blackmaw Hold", "Find a group and run Blackmaw Hold. The way in is in north-west Azshara, "
            .. "with a portal from Winterspring too. Click Skip when the run is over.", "G-A-D-BlackmawHold~21"),
        after(92069, "Claws That Rend, Tusks that Gore: work on it inside Blackmaw Hold.", "G-A-D-BlackmawHold~21"),
        after(92065, "Blackmaw Reclamation: work on it inside Blackmaw Hold.", "G-A-D-BlackmawHold~21"),
        after(92344, "Get to the Roots of It: work on it inside Blackmaw Hold.", "G-A-D-BlackmawHold~21"),
        handin(92069, 16, 42.4, 42.62, "In Azshara: talk to Ogtinc"),
        handin(92065, 16, 42.28, 20.13, "In Azshara: talk to Gatekeeper Rageroar"),
        handin(92344, 1657, 35.37, 8.4, "In Darnassus: talk to Mathrengyl Bearwalker"),
    },
})

-- Winterspring was scheduled after level 60, where its quests no longer
-- help. It sits next to Azshara and Blackmaw Hold, so it goes there.
-- (The Alliance chapter is planned by hand now, tools/qdb/plans/winterspring.py,
-- and carries its own title.)
ord("G-A-618-52~27", 83.7, 83.7)

-- Blackrock Spire sat between Dire Maul and Darnassus. It joins the other
-- Eastern Kingdoms dungeons at the end.
ord("G-A-D-BlackrockSpire", 84.8, 84.8)
retitle("G-A-D-BlackrockSpire", "Dungeon: Blackrock Spire: run it around level 59.5")

-- Battleground quests and a cloth donation that sends you to the Barrens.
cut("G-A-1657-54", { 8371, 8375, 8396, 8403, 98901, 7792 })

---------------------------------------------------------------------------
-- Horde
---------------------------------------------------------------------------

-- Drowned City: the Grom'gol chain that leads into it, and Krazek's two
-- quests, which the route stood on without a way to finish them.
cut("G-H-33-37", { 95789 })
new({
    key = "G-H-D-DrownedCity~21", gen = true, faction = "Horde", levels = { 35, 42 }, cont = "D",
    ord = { EK = 42.5, K = 42.5 },
    dungeon = true,
    title = "Dungeon: The Drowned City: run it around level 40",
    titles = { EK = "Dungeon: The Drowned City: run it around level 40", K = "Dungeon: The Drowned City: run it around level 40" },
    from = 40, to = 40.5,
    steps = {
        gate("The Drowned City", 35, 42, "G-H-D-DrownedCity~21"),
        S("accept", 95789, 33, 26.95, 77.21, "In Stranglethorn Vale: talk to Krazek"),
        S("accept", 95791, 33, 26.95, 77.21, "In Stranglethorn Vale: talk to Krazek"),
        S("accept", 629, 33, 32.27, 27.71, "In Stranglethorn Vale: talk to Kin'weelay"),
        S("do", 629, nil, nil, nil, "The Vile Reef: get a Tablet Shard from the sunken troll ruins off the west coast"),
        S("turnin", 629, 33, 32.27, 27.71, "In Stranglethorn Vale: talk to Kin'weelay"),
        S("accept", 95748, 33, 32.27, 27.71, "In Stranglethorn Vale: talk to Kin'weelay"),
        S("turnin", 95748, 33, 32.27, 27.71, "In Stranglethorn Vale: talk to Kin'weelay"),
        S("accept", 95770, 33, 32.27, 27.71, "In Stranglethorn Vale: talk to Kin'weelay"),
        S("accept", 95773, 33, 32.17, 28.9, "In Stranglethorn Vale: talk to Commander Aggro'gosh"),
        S("do", 95770, nil, nil, nil, "Locating the Lost City: follow the quest text"),
        S("do", 95773, nil, nil, nil, "Enemies in the Water: follow the quest text"),
        S("turnin", 95770, 33, 32.27, 27.71, "In Stranglethorn Vale: talk to Kin'weelay"),
        S("turnin", 95773, 33, 32.17, 28.9, "In Stranglethorn Vale: talk to Commander Aggro'gosh"),
        S("accept", 95775, 33, 32.27, 27.71, "In Stranglethorn Vale: talk to Kin'weelay"),
        S("accept", 95776, 33, 32.17, 28.9, "In Stranglethorn Vale: talk to Commander Aggro'gosh"),
        run("The Drowned City", "Find a group and run the Drowned City. The way in is off the west coast of "
            .. "Stranglethorn, north of Booty Bay. Click Skip when the run is over.", "G-H-D-DrownedCity~21"),
        after(95775, "The Drowned City: work on it inside.", "G-H-D-DrownedCity~21"),
        after(95776, "The Only Good Brinescale...: work on it inside the Drowned City.", "G-H-D-DrownedCity~21"),
        after(95789, "Shady Saltseers: work on it inside the Drowned City.", "G-H-D-DrownedCity~21"),
        after(95791, "The Saltseer Captain: work on it inside the Drowned City.", "G-H-D-DrownedCity~21"),
        handin(95775, 33, 32.27, 27.71, "In Stranglethorn Vale: talk to Kin'weelay"),
        handin(95776, 33, 32.17, 28.9, "In Stranglethorn Vale: talk to Commander Aggro'gosh"),
        handin(95789, 33, 26.95, 77.21, "In Stranglethorn Vale: talk to Krazek"),
        handin(95791, 33, 26.95, 77.21, "In Stranglethorn Vale: talk to Krazek"),
    },
})

-- Krol'dok Moulding drops inside and was never handed in.
add("G-H-D-KroldokStronghold", {
    after(94973, "Krol'dok Moulding: starts from an item inside.", "G-H-D-KroldokStronghold"),
    handin(94973, 16591, 59.92, 45.97, "In Riverglades: talk to Kreza Darkthorn"),
})

-- Razorfen Downs sat between Badlands and Stranglethorn. It now follows
-- Thousand Needles, next door. The Undercity pickup goes.
ord("G-H-D-RazorfenDowns", 48.5, 48.5)
retitle("G-H-D-RazorfenDowns", "Dungeon: Razorfen Downs: run it around level 42.5")
cut("G-H-D-RazorfenDowns", { 3341 })

-- Zul'Farrak: the Stranglethorn breadcrumb comes too late to pick up on the
-- way, and Tabetha's Task is for mages only.
cut("G-H-D-ZulFarrak", { 2864, 2861 })

-- Maraudon sat between Swamp of Sorrows and Stranglethorn. It now follows
-- Zul'Farrak, while the route is still in Kalimdor.
ord("G-H-D-Maraudon", 53.5, 53.5)
retitle("G-H-D-Maraudon", "Dungeon: Maraudon: run it around level 46")

-- Swamp of Sorrows side trip (levels 49-55) came after level 60. It goes
-- with the Sunken Temple, in the same zone. Blackrock Depths follows them
-- instead of sitting between Azshara and Un'Goro; its Undercity, Mulgore
-- and Tanaris pickups are off the way and go.
ord("G-H-8-49", 66.1, 66.1)
retitle("G-H-8-49", "Swamp of Sorrows: around level 50.5")
ord("G-H-D-BlackrockDepths", 66.2, 66.2)
retitle("G-H-D-BlackrockDepths", "Dungeon: Blackrock Depths: run it around level 51")
cut("G-H-D-BlackrockDepths", { 4133, 97197, 4324 })

-- Alcaz Prison: it had no quests and sat in the middle of the Hinterlands
-- and Searing Gorge. The chain carries on from The Missing Kor'kron, which
-- the Orgrimmar chapter already hands in to Nazeer Bloodpike.
drop("G-H-D-AlcazPrison")
new({
    key = "G-H-D-AlcazPrison~21", gen = true, faction = "Horde", levels = { 48, 53 }, cont = "D",
    ord = { EK = 69.5, K = 69.5 },
    dungeon = true,
    title = "Dungeon: Alcaz Prison: run it around level 52",
    titles = { EK = "Dungeon: Alcaz Prison: run it around level 52", K = "Dungeon: Alcaz Prison: run it around level 52" },
    from = 52, to = 52.5,
    steps = {
        gate("Alcaz Prison", 48, 53, "G-H-D-AlcazPrison~21"),
        S("accept", 95284, 15, 35.21, 30.66, "In Dustwallow Marsh: talk to Nazeer Bloodpike"),
        S("turnin", 95284, 15, 70.3, 18.85, "In Dustwallow Marsh: talk to Sergeant Ulka"),
        S("accept", 95285, 15, 70.3, 18.85, "In Dustwallow Marsh: talk to Sergeant Ulka"),
        S("turnin", 95285, 15, 70.3, 18.85, "In Dustwallow Marsh: talk to Sergeant Ulka"),
        S("accept", 95309, 15, 70.3, 18.85, "In Dustwallow Marsh: talk to Sergeant Ulka"),
        S("accept", 96332, 15, 70.3, 18.85, "In Dustwallow Marsh: talk to Sergeant Ulka"),
        S("accept", 96334, 15, 70.3, 18.85, "In Dustwallow Marsh: talk to Sergeant Ulka"),
        run("Alcaz Prison", "Find a group and run Alcaz Prison, on Alcaz Island off the north-east coast of "
            .. "Dustwallow. Click Skip when the run is over.", "G-H-D-AlcazPrison~21"),
        after(95309, "No Orc Left Behind: work on it inside Alcaz Prison.", "G-H-D-AlcazPrison~21"),
        after(96332, "A Little Payback: work on it inside Alcaz Prison.", "G-H-D-AlcazPrison~21"),
        after(96334, "Blood Red Bandanas: work on it inside Alcaz Prison.", "G-H-D-AlcazPrison~21"),
        handin(96332, 15, 70.3, 18.85, "In Dustwallow Marsh: talk to Sergeant Ulka"),
        handin(96334, 1637, 34.28, 39.35, "In Orgrimmar: talk to Eitrigg"),
    },
})

-- Blackmaw Hold, after Thunder Bluff where Get to the Roots of It is
-- picked up; Winterspring next to it, instead of after level 60.
new({
    key = "G-H-D-BlackmawHold~21", gen = true, faction = "Horde", levels = { 55, 60 }, cont = "D",
    ord = { EK = 78.5, K = 78.5 },
    dungeon = true,
    title = "Dungeon: Blackmaw Hold: run it around level 57",
    titles = { EK = "Dungeon: Blackmaw Hold: run it around level 57", K = "Dungeon: Blackmaw Hold: run it around level 57" },
    from = 57, to = 57.5,
    steps = {
        gate("Blackmaw Hold", 55, 60, "G-H-D-BlackmawHold~21"),
        run("Blackmaw Hold", "Find a group and run Blackmaw Hold. The way in is in north-west Azshara, "
            .. "with a portal from Winterspring too. Click Skip when the run is over.", "G-H-D-BlackmawHold~21"),
        after(92069, "Claws That Rend, Tusks that Gore: work on it inside Blackmaw Hold.", "G-H-D-BlackmawHold~21"),
        after(92065, "Blackmaw Reclamation: work on it inside Blackmaw Hold.", "G-H-D-BlackmawHold~21"),
        after(92343, "Get to the Roots of It: work on it inside Blackmaw Hold.", "G-H-D-BlackmawHold~21"),
        handin(92069, 16, 42.4, 42.62, "In Azshara: talk to Ogtinc"),
        handin(92065, 16, 42.28, 20.13, "In Azshara: talk to Gatekeeper Rageroar"),
        handin(92343, 1638, 75.65, 31.61, "In Thunder Bluff: talk to Nara Wildmane"),
    },
})
ord("G-H-618-52", 78.7, 78.7)
retitle("G-H-618-52", "Winterspring: around level 57")

ord("G-H-D-BlackrockSpire", 79.8, 79.8)
retitle("G-H-D-BlackrockSpire", "Dungeon: Blackrock Spire: run it around level 59")

-- Battleground quests and a cloth donation that sends you to the Barrens.
cut("G-H-1638-54", { 8367, 8369, 8430, 8439, 98893, 7820 })

---------------------------------------------------------------------------
-- Reputation gates
---------------------------------------------------------------------------
-- The Blackmaw furbolgs at Ursolan in Azshara and the Timbermaw inside their
-- hold are hostile until you are Neutral with Timbermaw Hold (faction 576),
-- so the route was sending you to "talk to" something that attacks you.
-- Source: magicgameworld.com Blackmaw Reclamation guide ("Neutral standing
-- lets you talk to the furbolg quest givers"). The quest data has no
-- friendliness for these NPCs; the list is every quest in the route that one
-- of them gives or takes. Their steps wait until your standing allows it.
WF:AddRepQuests(576, 4, "Timbermaw Hold", {
    86752, 86777, 86791, 86792, 86796, 86797, 86798, 86799, 86804, 86812,
    86813, 86927, 87346, 92065, 92066,
    86925, 86926 -- from the Legashi Cauldron, which only matters once An Unlikely Source is done
})

-- Barkskin Burrow (Mount Hyjal, faction 2747) gives its quests in batches
-- as your standing rises, and no published source says which standing opens
-- which. What Blake was offered at Unfriendly on 2026-12-05, after Meet the
-- Elders (the addon's own record of his game): Deal Dread to Deadwood and
-- Barkskin Beginnings from Elder Mistpaw, Windswept Wards from Thobon
-- Sapclaw, Barkbound Blessings from Suma Mossmane. Not offered: Shatter the
-- Stonewatchers and Deeproar Down (Elder Mistpaw), Mystic Mix and Wicked
-- Wisdom (Elder Pinespeaker). Fennar Mossmane and Dala Fairmaw were not
-- asked, but he walked past both looking for quests and took one from
-- Thobon, who is not in the route, so they most likely had nothing either:
-- Herbs of the Hollow, Water of Hyjal, Burrow Beetles. All seven wait for
-- Neutral, the next standing. If that is still too low the route drops them
-- at the NPC (WF:SeeOffers); if one is offered sooner the automation takes
-- it whenever that furbolg's window is opened. The faction is watched, so
-- the route looks again when the standing goes up a step (WF:StandingCheck).
WF:AddRepQuests(2747, 4, "Barkskin Burrow", { 93832, 95107, 95108, 93833, 93828, 93830, 93834 }, true)

---------------------------------------------------------------------------
-- Quests the route leaves out
---------------------------------------------------------------------------
-- Offered by NPCs the route visits but not part of it (see the notes at the
-- top of tools/qdb/plans/hyjal.py for each). The automation takes every
-- quest an NPC offers, so these ended up in the log with no steps: Blake got
-- Windswept Wards that way. They are left for the player to take by hand.
WF:AddLeave({
    [93827] = "its harpies are at the Shrine of Aviana and its hand-in back in the burrow, across the zone",
    [95273] = "a level 59 elite follow-up inside Deadwood Den",
    [96666] = "it asks for Friendly with the Barkskin, far more reputation than the quests give",
    [92189] = "it wants crafted goods", [92433] = "it wants crafted goods", [97119] = "it wants crafted goods",
    [91564] = "it wants crafted goods", [95769] = "it wants crafted goods", [90854] = "it wants crafted goods",
    [96077] = "it ends on another continent", [96529] = "it ends on another continent",
    [92101] = "it ends on another continent", [93510] = "it ends on another continent",
    [92102] = "it ends on another continent", [93551] = "it ends on another continent",
    [84146] = "it ends on another continent", [84212] = "it ends on another continent",
    [92017] = "half of it drops at the far side of the zone",
    [97010] = "a ride back across Dae'gun", [96494] = "a ride back across Dae'gun", [92011] = "a ride back across Dae'gun",
    [96558] = "an elite quest",
})

---------------------------------------------------------------------------
-- Quests that no longer exist
---------------------------------------------------------------------------
-- The Nightmare Incursion missions (Field Captain Arunnel in Feralas, Field
-- Captain Korlian in the Hinterlands) were still in the route: the quest
-- data lists them with a giver and a position, but its own text for each
-- says "This quest is no longer available within the game", and the NPCs
-- are not there. (Blake, level 52, sent to an empty spot at Feralas 48, 12.)
-- Every step of every such quest is cut, in every chapter.
local GONE = {}
for _, q in ipairs({
    81786, 81787, 81789, 81817, 81820, 81830, 81833, 81834, 81835, 81838,
    81850, 81851, 81852, 81855, 81856, 81858, 81859, 81860, 81861, 81864,
    81865, 81867, 81872, 81873, 81874
}) do GONE[q] = true end
for _, g in ipairs(WF.guides) do
    for _, st in ipairs(g.steps) do
        if st.q and GONE[st.q] then st.cut = true end
    end
end

---------------------------------------------------------------------------
-- Not for a levelling route
---------------------------------------------------------------------------
-- Battleground quests: handed out by the Horde Warbringer and the Alliance
-- Brigadier General, done in Alterac Valley, Arathi Basin, Warsong Gulch and
-- the Darkspear Islands. They were in the route as if they were zone quests.
-- Tooga's Quest and its follow-up Oasis (Tanaris): Tooga walks a long path
-- (warcraft.wiki.gg: "wanders around east of the north end of Thistleshrub
-- Valley"), is gone while someone else is walking him, and the quest is a
-- timed 30-minute escort across the whole zone. Blake was sent to a spot
-- where he was not. To have it back, take its two numbers out of this list.
for _, q in ipairs({
    8367, 8369, 8371, 8375, 8396, 8403, 8430, 8439, 98893, 98901,
    1560, 97540,
    -- Dungeon quests that sat in a zone chapter as if they were done outdoors.
    -- Blackmaw Pouches (and its repeat): "Enter Blackmaw Hold and recover 5
    -- Blackmaw Pouches", a level 60 quest shown in Azshara at level 55.
    -- Tome of Twilight: "Kill Nar'gurk within Krol'dok Stronghold".
    97327, 96246, 94984,
    -- The Videre Elixir and Meet at the Grave (Winterspring): a trip to
    -- Feralas and then to Tanaris in the middle of the Winterspring chapter.
    3909, 3912,
    -- Beads for Brerufa (Mount Hyjal) is not a quest you can take: her
    -- window goes straight to "hand over 8 Deadwood Tribal Beads". A step to
    -- pick it up could never finish, and Blake had to skip it by hand.
    93925,
}) do GONE[q] = true end
for _, g in ipairs(WF.guides) do
    for _, st in ipairs(g.steps) do
        if st.q and GONE[st.q] then st.cut = true end
    end
end

---------------------------------------------------------------------------
-- Level labels back in step
---------------------------------------------------------------------------
-- Moving chapters and adding dungeon stops leaves the neighbours' labels
-- behind: Azshara still read "51 to 52" straight after dungeons at 51.5.
-- Walk each side's route in order and never let a label start lower than
-- the one before it ended; a chapter pushed up keeps the gain it had. This
-- reads the order as it is now, so it stays right after a rebuild too.
local function num(v)
    v = math.floor(v * 2 + 0.5) / 2
    if v > 60 then v = 60 end
    return v == math.floor(v) and string.format("%d", v) or string.format("%.1f", v)
end

local function label(title)
    -- name, kind, start, finish
    local name, a, b = title:match("^(.-): level ([%d.]+) to ([%d.]+)$")
    if name then return name, "span", tonumber(a), tonumber(b) end
    name, a = title:match("^(.-): level ([%d.]+), a short stop$")
    if name then return name, "short", tonumber(a) end
    name, a = title:match("^(.-): run it around level ([%d.]+)$")
    if name then return name, "run", tonumber(a) end
    name, a = title:match("^(.-): around level ([%d.]+)$")
    if name then return name, "around", tonumber(a) end
end

local function resequence(faction, home)
    local list = {}
    for _, g in ipairs(WF.guides) do
        -- starting zones run side by side, one per race: leave them be
        -- (hand-planned chapters state their own levels and are left as written)
        if g.faction == faction and g.gen and g.ord and g.titles and not g.races and not g.hand then list[#list + 1] = g end
    end
    table.sort(list, function(x, y) return (x.ord[home] or 0) < (y.ord[home] or 0) end)
    local at = 0
    for _, g in ipairs(list) do
        local name, kind, a, b = label(g.titles[home] or "")
        if name then
            if a < at then
                if b then b = math.min(60, b + (at - a)) end
                a = at
            end
            if kind == "span" and tonumber(num(b)) <= tonumber(num(a)) then kind = "short" end
            if kind == "span" then g.titles[home] = name .. ": level " .. num(a) .. " to " .. num(b)
            elseif kind == "short" then g.titles[home] = name .. ": level " .. num(a) .. ", a short stop"
            elseif kind == "run" then g.titles[home] = name .. ": run it around level " .. num(a)
            else g.titles[home] = name .. ": around level " .. num(a) end
            at = math.max(at, b or a)
        end
    end
end

for _, faction in ipairs({ "Alliance", "Horde" }) do
    resequence(faction, "EK")
    resequence(faction, "K")
end
for _, g in ipairs(WF.guides) do
    if g.titles and g.titles.EK then g.title = g.titles.EK end
end

---------------------------------------------------------------------------
-- Elite quests
---------------------------------------------------------------------------
-- Quests the game types Elite: group quests. The quest data cannot tell
-- (Celastrus the Bitter was routed to a solo warrior; Luck Be With You sends
-- you among elite giants for shards on the ground), so the list is kept from
-- public sources in tools/qdb/elite_quests.txt. The route leaves these alone
-- unless "I have a group" is ticked in the settings (see WF:EliteQuest).
-- ELITE-BEGIN (written by tools/qdb/elite.py from elite_quests.txt; do not edit by hand)
WF:AddElite({
    19, 55, 105, 115, 155, 169, 176, 193, 197, 202, 206, 208,
    211, 228, 248, 249, 253, 255, 256, 271, 278, 303, 304, 314,
    424, 442, 450, 452, 474, 504, 518, 519, 520, 531, 541, 547,
    591, 611, 613, 628, 629, 630, 633, 639, 640, 643, 644, 645,
    646, 652, 656, 673, 679, 680, 682, 684, 685, 694, 695, 696,
    697, 705, 706, 717, 731, 735, 762, 793, 969, 1089, 1100, 1107,
    1150, 1151, 1166, 1172, 1173, 1380, 1381, 1383, 1424, 1488, 2078, 2203,
    2499, 2501, 2721, 2935, 2937, 2944, 2954, 2993, 2994, 3062, 3127, 3181,
    3182, 3372, 3452, 3463, 3510, 3514, 3566, 3602, 3627, 3628, 3962, 4021,
    4182, 4787, 5054, 5055, 5056, 5063, 5065, 5067, 5068, 5088, 5098, 5121,
    5124, 5151, 5153, 5156, 5164, 5166, 5167, 5168, 5247, 5264, 5265, 5342,
    5344, 5461, 5462, 5465, 5803, 5804, 5862, 5944, 5981, 6025, 6041, 6135,
    6136, 6145, 6146, 6147, 6148, 6184, 6185, 6283, 6284, 6481, 6570, 6621,
    6641, 6921, 7701, 7816, 7845, 7846, 7847, 7849, 7850, 7861, 7862, 8283,
    8304, 8306, 8308, 8309, 8310, 8314, 8315, 8331, 8332, 8341, 8348, 8349,
    8361, 8362, 8363, 8481, 8498, 8501, 8502, 8507, 8534, 8535, 8536, 8537,
    8538, 8539, 8551, 8552, 8687, 8731, 8737, 8738, 8739, 8740, 8770, 8771,
    8772, 8773, 8774, 8775, 8776, 8777, 8829, 8928, 8970, 87318, 87491, 88756,
    88757, 88758, 91548, 91611, 91685, 91752, 91775, 91777, 91794, 91923, 92169, 92329,
    92446, 92706, 92833, 92858, 92867, 92878, 92959, 93318, 93422, 93444, 94533, 94670,
    94679, 94739, 94768, 94890, 94926, 94962, 94964, 94965, 95063, 95120, 95284, 95427,
    95433, 95562, 95882, 95885, 95912, 95935, 95936, 95986, 95991, 95992, 95999, 96085,
    96105, 96222, 96255, 96261, 96983, 97003, 97005, 97250, 97386, 97405, 97490, 97821,
    98216, 98283, 98291, 98293, 98297, 98310, 98403, 98427, 99052, 99156, 99258,
})
-- ELITE-END
