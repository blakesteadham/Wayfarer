-- Gathering loops, written by tools/qdb/farm.py. Do not edit by hand.
-- Vein spawns from the QuestieDB Forever dataset. Only on when chosen (chapter picker or /wf farm).
local _, WF = ...
local TIP

TIP = "Needs Mining 275 to mine here, 300 for Heavy Thorium (Rich Thorium grows here too). Heavy Thorium Ore is smelted only at a Molten Foundry. Careful in Mourning's Rest (the Fleshflayer Raveners' disease slows you) and in the middle of Dae'Gun (patrolling Doomguards). Keep Find Minerals on: the line runs past the veins, your minimap shows them. /wf farm off (or Automatic in the chapter picker) stops it."
WF:AddGuide({
    key = "FARM-mine-hyjal-A", faction = "Alliance", pinOnly = true, loop = true, farm = "mine-hyjal",
    levels = { 1, 60 }, ord = { EK = 1000, K = 1000 },
    title = "Mining loop: Mount Hyjal (Thorium)",
    path = { 64.30, 24.97, 62.08, 47.55, 67.06, 47.98, 65.45, 41.86, 70.64, 35.70, 69.19, 30.93, 79.65, 26.34, 83.05, 26.66, 81.36, 44.05, 77.95, 40.98, 71.59, 43.05, 72.85, 50.40, 68.36, 66.84, 86.20, 69.97, 74.21, 81.27, 67.11, 84.87, 61.84, 87.11, 56.26, 79.82, 59.74, 66.88, 51.28, 77.14, 51.13, 82.00, 51.13, 89.66, 36.31, 81.74, 31.48, 83.88, 33.67, 73.27, 37.22, 74.41, 39.78, 65.70, 21.36, 62.96, 18.94, 70.00, 16.75, 62.25, 22.00, 49.26, 28.04, 54.78, 33.06, 49.74, 34.43, 40.00, 38.16, 48.19, 41.04, 54.20, 43.89, 50.60, 47.07, 53.95, 45.94, 60.20, 52.51, 62.64, 52.04, 55.99, 57.02, 48.13, 54.22, 47.47, 49.94, 46.33, 43.96, 28.96, 48.74, 28.97, 53.96, 28.53, 56.04, 33.02 },
    steps = {
        { t = "farm", az = 616, x = 64.30, y = 24.97, text = "Follow the mining line round Mount Hyjal and mine the veins along it.", tip = TIP },
    },
})

WF:AddGuide({
    key = "FARM-mine-hyjal-H", faction = "Horde", pinOnly = true, loop = true, farm = "mine-hyjal",
    levels = { 1, 60 }, ord = { EK = 1000, K = 1000 },
    title = "Mining loop: Mount Hyjal (Thorium)",
    path = { 64.30, 24.97, 62.08, 47.55, 67.06, 47.98, 65.45, 41.86, 70.64, 35.70, 69.19, 30.93, 79.65, 26.34, 83.05, 26.66, 81.36, 44.05, 77.95, 40.98, 71.59, 43.05, 72.85, 50.40, 68.36, 66.84, 86.20, 69.97, 74.21, 81.27, 67.11, 84.87, 61.84, 87.11, 56.26, 79.82, 59.74, 66.88, 51.28, 77.14, 51.13, 82.00, 51.13, 89.66, 36.31, 81.74, 31.48, 83.88, 33.67, 73.27, 37.22, 74.41, 39.78, 65.70, 21.36, 62.96, 18.94, 70.00, 16.75, 62.25, 22.00, 49.26, 28.04, 54.78, 33.06, 49.74, 34.43, 40.00, 38.16, 48.19, 41.04, 54.20, 43.89, 50.60, 47.07, 53.95, 45.94, 60.20, 52.51, 62.64, 52.04, 55.99, 57.02, 48.13, 54.22, 47.47, 49.94, 46.33, 43.96, 28.96, 48.74, 28.97, 53.96, 28.53, 56.04, 33.02 },
    steps = {
        { t = "farm", az = 616, x = 64.30, y = 24.97, text = "Follow the mining line round Mount Hyjal and mine the veins along it.", tip = TIP },
    },
})

TIP = "Small Thorium needs Mining 245, Rich Thorium 275. Veins in the caves and gorges count too: watch for the demons in Darkwhisper Gorge. Keep Find Minerals on: the line runs past the veins, your minimap shows them. /wf farm off (or Automatic in the chapter picker) stops it."
WF:AddGuide({
    key = "FARM-mine-winterspring-A", faction = "Alliance", pinOnly = true, loop = true, farm = "mine-winterspring",
    levels = { 1, 60 }, ord = { EK = 1000, K = 1000 },
    title = "Mining loop: Winterspring (Thorium, Truesilver, Mithril)",
    path = { 48.22, 6.46, 54.82, 10.51, 54.22, 13.34, 60.60, 15.88, 66.67, 28.15, 64.64, 29.72, 64.63, 34.55, 70.72, 37.30, 70.83, 39.70, 67.17, 38.37, 65.29, 58.61, 66.51, 60.81, 63.25, 67.71, 66.17, 69.23, 59.56, 78.26, 61.16, 80.35, 62.43, 82.69, 59.02, 84.41, 58.41, 88.77, 53.47, 89.18, 52.22, 85.61, 57.36, 72.48, 61.10, 68.09, 61.15, 63.96, 59.60, 63.40, 57.10, 55.29, 53.44, 53.66, 53.44, 51.65, 55.67, 51.59, 56.02, 44.32, 56.73, 42.56, 53.29, 44.19, 44.83, 44.32, 40.46, 44.55, 34.91, 44.33, 31.82, 47.59, 31.66, 38.74, 33.50, 36.59, 37.34, 38.49, 37.43, 35.25, 40.70, 35.78, 42.60, 33.26, 44.13, 37.81, 47.75, 35.75, 49.88, 41.01, 55.15, 39.25, 53.60, 36.42, 57.32, 32.84, 54.87, 26.92, 56.29, 25.63, 51.54, 18.58 },
    steps = {
        { t = "farm", az = 618, x = 48.22, y = 6.46, text = "Follow the mining line round Winterspring and mine the veins along it.", tip = TIP },
    },
})

WF:AddGuide({
    key = "FARM-mine-winterspring-H", faction = "Horde", pinOnly = true, loop = true, farm = "mine-winterspring",
    levels = { 1, 60 }, ord = { EK = 1000, K = 1000 },
    title = "Mining loop: Winterspring (Thorium, Truesilver, Mithril)",
    path = { 48.22, 6.46, 54.82, 10.51, 54.22, 13.34, 60.60, 15.88, 66.67, 28.15, 64.64, 29.72, 64.63, 34.55, 70.72, 37.30, 70.83, 39.70, 67.17, 38.37, 65.29, 58.61, 66.51, 60.81, 63.25, 67.71, 66.17, 69.23, 59.56, 78.26, 61.16, 80.35, 62.43, 82.69, 59.02, 84.41, 58.41, 88.77, 53.47, 89.18, 52.22, 85.61, 57.36, 72.48, 61.10, 68.09, 61.15, 63.96, 59.60, 63.40, 57.10, 55.29, 53.44, 53.66, 53.44, 51.65, 55.67, 51.59, 56.02, 44.32, 56.73, 42.56, 53.29, 44.19, 44.83, 44.32, 40.46, 44.55, 34.91, 44.33, 31.82, 47.59, 31.66, 38.74, 33.50, 36.59, 37.34, 38.49, 37.43, 35.25, 40.70, 35.78, 42.60, 33.26, 44.13, 37.81, 47.75, 35.75, 49.88, 41.01, 55.15, 39.25, 53.60, 36.42, 57.32, 32.84, 54.87, 26.92, 56.29, 25.63, 51.54, 18.58 },
    steps = {
        { t = "farm", az = 618, x = 48.22, y = 6.46, text = "Follow the mining line round Winterspring and mine the veins along it.", tip = TIP },
    },
})

TIP = "Small Thorium needs Mining 245, Rich Thorium 275. The same spots can hold any of these ores. Keep Find Minerals on: the line runs past the veins, your minimap shows them. /wf farm off (or Automatic in the chapter picker) stops it."
WF:AddGuide({
    key = "FARM-mine-epl-A", faction = "Alliance", pinOnly = true, loop = true, farm = "mine-epl",
    levels = { 1, 60 }, ord = { EK = 1000, K = 1000 },
    title = "Mining loop: Eastern Plaguelands (Thorium, Truesilver, Mithril)",
    path = { 61.19, 7.55, 60.09, 15.64, 53.58, 22.85, 23.88, 23.19, 27.59, 34.95, 34.54, 38.72, 35.82, 46.02, 38.76, 35.53, 45.88, 35.66, 49.56, 40.64, 44.88, 49.52, 50.95, 51.13, 49.83, 54.51, 48.69, 56.84, 46.75, 60.77, 35.68, 64.10, 31.70, 55.92, 16.95, 56.53, 17.11, 71.89, 29.24, 72.25, 37.77, 75.48, 44.48, 69.08, 48.50, 66.09, 57.92, 72.47, 66.34, 68.42, 66.34, 59.17, 60.41, 60.52, 58.87, 51.17, 64.40, 55.13, 67.47, 51.88, 66.87, 47.35, 74.35, 38.72, 77.35, 35.74, 65.56, 40.72, 60.21, 32.90, 56.42, 25.02, 63.94, 21.91, 64.52, 12.37 },
    steps = {
        { t = "farm", az = 139, x = 61.19, y = 7.55, text = "Follow the mining line round Eastern Plaguelands and mine the veins along it.", tip = TIP },
    },
})

WF:AddGuide({
    key = "FARM-mine-epl-H", faction = "Horde", pinOnly = true, loop = true, farm = "mine-epl",
    levels = { 1, 60 }, ord = { EK = 1000, K = 1000 },
    title = "Mining loop: Eastern Plaguelands (Thorium, Truesilver, Mithril)",
    path = { 61.19, 7.55, 60.09, 15.64, 53.58, 22.85, 23.88, 23.19, 27.59, 34.95, 34.54, 38.72, 35.82, 46.02, 38.76, 35.53, 45.88, 35.66, 49.56, 40.64, 44.88, 49.52, 50.95, 51.13, 49.83, 54.51, 48.69, 56.84, 46.75, 60.77, 35.68, 64.10, 31.70, 55.92, 16.95, 56.53, 17.11, 71.89, 29.24, 72.25, 37.77, 75.48, 44.48, 69.08, 48.50, 66.09, 57.92, 72.47, 66.34, 68.42, 66.34, 59.17, 60.41, 60.52, 58.87, 51.17, 64.40, 55.13, 67.47, 51.88, 66.87, 47.35, 74.35, 38.72, 77.35, 35.74, 65.56, 40.72, 60.21, 32.90, 56.42, 25.02, 63.94, 21.91, 64.52, 12.37 },
    steps = {
        { t = "farm", az = 139, x = 61.19, y = 7.55, text = "Follow the mining line round Eastern Plaguelands and mine the veins along it.", tip = TIP },
    },
})

