-- A plan written for one character: Blak, Dwarf Warrior, level 47.5, standing
-- at the Ruins of Solarsal in Feralas with his hearth at Feathermoon
-- (snapshot of 21 Nov 2026). It clears the Feralas quests already in his
-- log, then the Tanaris quests in his log, holds at a level gate until he
-- is 48, and only then runs Maraudon, for which he holds all five Alliance
-- quests.
--
-- Where the positions come from:
--   * Feralas objectives: the game's own map markers for his quests, as
--     reported by his client.
--   * Quest givers, Tanaris locations and Maraudon details: Forever quest
--     databases and zone and dungeon guides (Nov 2026).
--   * Steps with no position rely on the game's marker for that quest, or
--     are inside Maraudon where an addon cannot get a position at all.
local _, WF = ...
local F, D, DW, T = "Feralas", "Desolace", "Dustwallow Marsh", "Tanaris"

local function S(t, q, name, text, zone, x, y, extra)
    local step = { t = t, q = q, name = name, text = text, zone = zone, x = x, y = y }
    if extra then for k, v in pairs(extra) do step[k] = v end end
    return step
end

-- A step given by quest ID and area ID (16651 is Shen'dralas, 405 Desolace).
local function G(t, q, x, y, text, az, objText)
    return { t = t, q = q, az = az or 16651, x = x, y = y, text = text, objText = objText, exact = true }
end

local MARA = { area = "maraudon" }
local COVE = { area = "cove" }

WF:AddGuide({
    key = "Blak-47",
    faction = "Alliance",
    char = "Blak",
    levels = { 46, 50 },
    title = "To 48, then Maraudon",
    steps = {
        -- Feralas mainland loop
        S("do", 2821, "The Mark of Quality", "Take the Feathermoon boat to the mainland, then hunt yetis in Feral Scar Vale",
            F, 54.0, 56.5, { area = "feralas" }),
        S("do", 2982, "The High Wilderness", "Kill Gordunni ogres at the Ruins of Isildien", F, 61.0, 56.0, { area = "feralas" }),
        S("turnin", 4131, "The Woodpaw Gnolls", "Hand in at the Woodpaw gnoll camp", F, 73.0, 56.0),
        S("note", nil, "Click Skip when done", "Hearth back to Feathermoon Stronghold"),
        S("turnin", 2821, "The Mark of Quality", "Talk to Pratt McGrubben", F, 30.63, 42.71),
        S("turnin", 2982, "The High Wilderness", "Hand in The High Wilderness at Feathermoon"),
        -- Tanaris loop: robot, pirate cove, Steamwheedle Port
        S("note", nil, "Click Skip when you land", "Fly to Gadgetzan in Tanaris"),
        S("turnin", 351, "Find OOX-17/TN!", "Take the beacon to the homing robot in the hills east of the Gaping Chasm", T, 60.2, 64.7),
        S("goto", nil, nil, "Head to the tunnel on the east coast that leads into Lost Rigger Cove", T, 68.5, 41.4, { r = 20 }),
        S("do", 8366, "Southsea Shakedown", "Kill the four kinds of Southsea pirates around Lost Rigger Cove", T, 74.0, 46.0, COVE),
        S("do", 8365, "Pirate Hats Ahoy!", "Keep killing pirates for their hats", T, 74.0, 46.0, COVE),
        S("do", 2873, "Stoley's Shipment", "Take the shipment from the top floor of the north-west house", T, 72.6, 46.8, COVE),
        S("turnin", 8366, "Southsea Shakedown", "Go north to Security Chief Bilgewhizzle at Steamwheedle Port", T, 67.1, 23.9),
        S("turnin", 2873, "Stoley's Shipment", "Talk to Stoley", T, 67.1, 24.0),
        S("turnin", 8365, "Pirate Hats Ahoy!", "Talk to Haughty Modiste", T, 66.6, 22.3),
        -- Shen'dralas: the chain that ends in Rot and Regret, the one Maraudon
        -- pick-up Blak is missing. Positions from the Forever quest data.
        { t = "note", text = "Fly to Nijel's Point and ride south to Shen'dralas for the Rot and Regret chain (new Maraudon quest)",
            name = "Click Skip when you are there" },
        G("turnin", 93644, 35.17, 46.61, "Hand in Tattered Journal to Mordent Evenshade"),
        G("accept", 92914, 43.65, 34.31, "Read the Shen'dralar Pylon"),
        G("do", 92914, 72.76, 23.11, "Find the eastern pylon", nil, "Eastern"),
        -- The quest data only lists the eastern pylon. The temple one has no
        -- recorded spot, so this step follows the game's own quest marker.
        G("do", 92914, nil, nil, "Find the remaining pylon at the temple (Pylon Protectors guard it, around 47, 77)"),
        G("turnin", 92914, 35.17, 46.61, "Talk to Mordent Evenshade"),
        G("accept", 96010, 35.17, 46.61, "Talk to Mordent Evenshade"),
        G("do", 96010, 68.05, 78.92, "Collect Pylon Fragments at the Magram village", 405, "Pylon Fragment"),
        G("do", 96010, 36.18, 85.64, "Collect Pylon Shards at the Gelkis village", 405, "Pylon Shard"),
        G("turnin", 96010, 35.17, 46.61, "Talk to Mordent Evenshade"),
        G("accept", 96018, 35.17, 46.61, "Talk to Mordent Evenshade"),
        -- Powering the Pylons, step by step. From Wowhead's Forever page and
        -- its player comments, and warcraftmaps.com (read 22 Nov 2026).
        G("do", 96018, 46.0, 78.1, "Go into the big temple, up the ramp to the top floor, and click the Mana Sieve", nil, "Mana Sieve"),
        G("do", 96018, 43.5, 34.2, "Use the Mana Sieve on floating mana orbs until you hold 4 Coalesced Mana Crystals (8 covers both pylons). At the western pylon, use the Pile of Pylon Parts from your bags", nil, "Western"),
        G("do", 96018, 73.0, 23.3, "With 4 more crystals, use the Pile of Pylon Parts at the eastern pylon", nil, "Eastern"),
        G("turnin", 96018, 35.17, 46.61, "Talk to Mordent Evenshade"),
        G("accept", 93016, 35.17, 46.61, "Talk to Mordent Evenshade"),
        G("turnin", 93016, 35.17, 46.61, "Talk to Mordent Evenshade again"),
        G("accept", 93394, 35.17, 46.61, "Talk to Mordent Evenshade"),
        G("turnin", 93394, 47.37, 76.46, "Talk to Magister Kirandis inside the temple"),
        G("accept", 93341, 53.32, 76.02, "Talk to Mithera"),
        G("do", 93341, 70.21, 79.71, "Examine the pedestal in the Forlorn Gardens"),
        G("turnin", 93341, 53.32, 76.02, "Talk to Mithera"),
        G("accept", 93594, 53.32, 76.02, "Talk to Mithera"),
        G("turnin", 93594, 69.66, 71.78, "Talk to Woodwyrd in the Forlorn Gardens"),
        G("accept", 93404, 69.66, 71.78, "Talk to Woodwyrd for Rot and Regret"),
        -- Hold here until 48
        { t = "level", level = 48, text = "Reach level 48 before Maraudon",
            name = "Short? Kill Zul'Farrak trolls for Troll Temper (5 to go), or fly your two finished quests to Darnassus" },
        -- Maraudon, part one: everything that is OUTSIDE the instance portal.
        -- Do this before queueing, since a group formed for the dungeon may
        -- not want to clear the outer caves. Positions from the Forever quest
        -- data (these are in Desolace, so the arrow works).
        S("goto", nil, nil, "Travel to the Maraudon entrance in the Valley of Spears, Desolace. The caves inside are elite: go carefully or bring a friend", D, 30.0, 62.0, { r = 60 }),
        G("accept", 7044, 31.9, 63.8, "Take Legends of Maraudon from Cavindra in the outer caves", 405),
        S("goto", nil, nil, "Kill the Nameless Prophet (he walks around here) for the Amulet of Spirits", D, 28.15, 62.39, { r = 15 }),
        S("goto", nil, nil, "Kill the khan Kolk, then use the Amulet of Spirits and kill his spirit for its gem", D, 29.82, 60.3, { r = 12 }),
        S("goto", nil, nil, "Kill the khan Gelk and his spirit the same way (orange side)", D, 29.05, 57.15, { r = 12 }),
        S("goto", nil, nil, "Kill the khan Magra and his spirit the same way", D, 35.18, 60.2, { r = 12 }),
        G("do", 7041, 33.22, 65.67, "Orange side, still outside the portal: fill the Coated Cerulean Vial at the orange crystal pool", 405, "Filled Cerulean Vial"),
        G("do", 7070, 28.0, 54.6, "Purple side, still outside the portal: kill Shadowshard Rumblers and Smashers for 10 fragments", 405),
        -- Part two: the instance itself
        S("note", nil, "Click Skip when you have a group", "Outside work done. Now find a group for Maraudon. Still to do inside: the last two khans, the vines, the carvings, the Vial of Earth Song Water and the Princess"),
        { t = "do", q = 93404, exact = true, area = "maraudon", text = "Rot and Regret: recover a Vial of Earth Song Water inside Maraudon" },
        S("do", 7067, "The Pariah's Instructions",
            "Inside: kill the last two khans, Maraudos and Veng, and their spirits, then you have the Amulet of Union",
            nil, nil, nil, MARA),
        -- Inside the instance
        S("do", 7041, "Vyletongue Corruption",
            "Orange side, inside: use the filled vial on the Vylestem Vines",
            nil, nil, nil, MARA),
        S("do", 7028, "Twisted Evils", "Collect Theradric Crystal Carvings from enemies throughout the dungeon",
            nil, nil, nil, MARA),
        S("do", 7065, "Corruption of Earth and Seed", "Kill Princess Theradras, the last boss", nil, nil, nil, MARA),
        -- Hand-ins, south to north through Desolace, then Theramore
        G("turnin", 93404, 69.66, 71.78, "Rot and Regret: back to Woodwyrd in Shen'dralas"),
        S("turnin", 7067, "The Pariah's Instructions", "Find the Centaur Pariah, who patrols south of Mannoroc Coven", D, 50.4, 86.6),
        S("turnin", 7028, "Twisted Evils", "Talk to Willow at Kormek's Hut", D, 62.2, 39.6),
        S("turnin", 7041, "Vyletongue Corruption", "Talk to Talendria at Nijel's Point", D, 68.4, 8.8),
        S("turnin", 7065, "Corruption of Earth and Seed", "Talk to Keeper Marandis at Nijel's Point"),
        S("turnin", 7070, "Shadowshard Fragments", "Fly to Theramore and climb the mage tower to Archmage Tervosh", DW, 66.4, 49.3),
    },
})
