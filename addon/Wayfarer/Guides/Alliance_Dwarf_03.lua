-- Dun Morogh, chapter 3: Ironforge, Misty Pine Refuge, Gol'Bolar Quarry and
-- the gates (about 9-12). Sources and precision as in chapter 2.
-- Left out on purpose: Protecting the Herd (elite), Data Hoarders and The
-- Quarry's Smith (no reliable data yet).
local _, WF = ...
local Z = "Dun Morogh"
local IF = "Ironforge"

local function S(t, q, name, text, x, y, extra)
    local step = { t = t, q = q, name = name, text = text, zone = Z, x = x, y = y }
    if extra then for k, v in pairs(extra) do step[k] = v end end
    return step
end

WF:AddGuide({
    key = "A-Dwarf-03",
    faction = "Alliance",
    races = { Dwarf = true, Gnome = true },
    levels = { 8, 13 },
    title = "Eastern Dun Morogh",
    steps = {
        -- Kharanos, then Ironforge
        S("accept", nil, "Call of Fire", "Talk to Ingrid Dunwald for your fire totem quest", 47.6, 52.0,
            { class = "SHAMAN", minLevel = 10, key = "cof1" }),
        S("accept", 96408, "A Visitor to Dun Morogh", "Talk to Beldin Steelgrill at the depot", 50.4, 49.1),
        S("turnin", 291, "The Reports", "Go through the Gates of Ironforge to Senator Barin Redstone", 39.5, 57.5, { zone = IF }),
        S("note", nil, "Click Skip when done", "Get the flight path from Gryth Thurden", 55.5, 47.7, { zone = IF }),
        -- Misty Pine Refuge
        S("turnin", 99158, "Dawn in the Mountains", "Head east to Father Gavin at Misty Pine Refuge", 57.7, 44.9),
        S("accept", 99159, "Finding Warmth", "Talk to Father Gavin", 57.7, 44.9),
        S("do", 99159, "Finding Warmth", "Gather Mostly Dry Firewood from fallen logs", 56.0, 52.2),
        S("turnin", 99159, "Finding Warmth", "Return to Father Gavin", 57.7, 44.9),
        S("accept", 99160, "Rime's Wrath", "Talk to Father Gavin", 57.7, 44.9),
        S("accept", 99162, "Treacherous Cold", "Talk to Father Gavin", 57.7, 44.9),
        S("do", 99160, "Rime's Wrath", "Kill Minor Ice Elementals", 55.3, 45.1, { area = "refuge" }),
        S("do", 99162, "Treacherous Cold", "Recover the three lost rifles", 53.2, 58.8, { area = "refuge" }),
        S("turnin", 99160, "Rime's Wrath", "Return to Father Gavin", 57.7, 44.9),
        S("turnin", 99162, "Treacherous Cold", "Talk to Father Gavin", 57.7, 44.9),
        S("accept", 99161, "Rime's Wrath", "Take the second part from Father Gavin", 57.7, 44.9),
        S("do", 99161, "Rime's Wrath", "Kill Avala and take her core", 58.3, 42.1),
        S("turnin", 99161, "Rime's Wrath", "Return to Father Gavin", 57.7, 44.9),
        -- Amberstill Ranch and Gol'Bolar Quarry
        S("accept", 95212, "Never Saddle on Quality", "Talk to Rudra Amberstill at the ranch", 63.1, 49.9),
        S("turnin", 96408, "A Visitor to Dun Morogh", "Talk to Earthseer Farsen", 64.87, 58.47),
        S("accept", 96392, "Farsen's Watch", "Talk to Earthseer Farsen", 64.87, 58.47),
        S("do", 96392, "Farsen's Watch", "Use Farsen's Far Sight beside him", 64.87, 58.47),
        S("turnin", 96392, "Farsen's Watch", "Talk to Earthseer Farsen", 64.87, 58.47),
        S("accept", 96390, "Nip 'Em in the Bud", "Talk to Earthseer Farsen", 64.87, 58.47),
        S("accept", 433, "The Public Servant", "Talk to Senator Mehr Stonehallow at the quarry", 68.7, 56.0),
        S("accept", 432, "Those Blasted Troggs!", "Talk to Foreman Stonebrow", 69.1, 56.3),
        S("do", 432, "Those Blasted Troggs!", "Kill Rockjaw Skullthumpers", 70.7, 55.0, { area = "quarry" }),
        S("do", 433, "The Public Servant", "Kill Rockjaw Bonesnappers", 71.6, 53.1, { area = "quarry" }),
        S("accept", 95213, "Stolen Blasting Powder", "Loot an Empty Powder Keg from the troggs and use it", 71.3, 53.6, { area = "quarry" }),
        S("turnin", 95213, "Stolen Blasting Powder", "Take the keg to Quarrymaster Thesten", 69.2, 54.8),
        S("accept", 95214, "Stolen Blasting Powder", "Talk to Quarrymaster Thesten", 69.2, 54.8),
        S("turnin", 433, "The Public Servant", "Talk to Senator Mehr Stonehallow", 68.7, 56.0),
        S("turnin", 432, "Those Blasted Troggs!", "Talk to Foreman Stonebrow", 69.1, 56.3),
        -- Helm's Bed Lake
        S("do", 95214, "Stolen Blasting Powder", "Take blasting powder back from the troggs by the lake", 73.4, 55.1, { area = "lake" }),
        S("do", 95212, "Never Saddle on Quality", "Hunt Elder Snow Leopards for a pristine pelt", 75.9, 56.6, { area = "lake" }),
        S("do", 96390, "Nip 'Em in the Bud", "Kill Dark Iron Spies", 77.5, 61.2, { area = "lake" }),
        S("accept", 96391, "Underground Map", "Pick up the Dark Iron Map", 77.4, 61.3, { area = "lake" }),
        -- Hand-ins on the way back west
        S("turnin", 95214, "Stolen Blasting Powder", "Return to Quarrymaster Thesten", 69.2, 54.8),
        S("turnin", 96391, "Underground Map", "Take the map to Earthseer Farsen", 64.87, 58.47),
        S("turnin", 96390, "Nip 'Em in the Bud", "Talk to Earthseer Farsen", 64.87, 58.47),
        S("turnin", 95212, "Never Saddle on Quality", "Return to Rudra Amberstill", 63.1, 49.9),
        -- The gates, on the way out to Loch Modan
        S("accept", 419, "The Lost Pilot", "Head east to Pilot Hammerfoot at the North Gate Outpost", 83.9, 39.2),
        S("turnin", 419, "The Lost Pilot", "Find the dwarven corpse", 79.7, 36.2),
        S("accept", 417, "A Pilot's Revenge", "Read the corpse's note", 79.7, 36.2),
        S("do", 417, "A Pilot's Revenge", "Kill Mangeclaw", 78.3, 37.8),
        S("turnin", 417, "A Pilot's Revenge", "Return to Pilot Hammerfoot", 83.9, 39.2),
        S("turnin", nil, "Call of Fire", "Talk to Bruegs Kindleborn near the South Gate", 87.9, 44.8, { class = "SHAMAN", key = "cof1" }),
        S("accept", nil, "Call of Fire", "Take the next part from Bruegs Kindleborn", 87.9, 44.8,
            { class = "SHAMAN", key = "cof2", notq = { "cof1" } }),
    },
})
