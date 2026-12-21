-- Profession quest chapters, written by tools/qdb/profs.py. Do not edit by hand.
-- Only on when chosen (/wf prof <name>, or the chapter picker). Sources per chapter below.
local _, WF = ...

WF:AddChoose({ 5284, 82662, 5302, 5283, 85713, 5301, 85712, 5305, 8869, 5306, 5307 }, "is a specialization choice, so it was not accepted for you. Accept it yourself if it is the one you want.")
WF:AddChoose({ 3526, 3629, 3630, 3632, 3633, 3634, 3635, 3637, 3638, 3640, 3642, 4181 }, "is a specialization choice, so it was not accepted for you. Accept it yourself if it is the one you want.")
WF:AddChoose({ 5141, 5143, 5144, 5145, 5146, 5148 }, "is a specialization choice, so it was not accepted for you. Accept it yourself if it is the one you want.")

-- Blacksmithing: become a Weaponsmith (Alliance). Sources: wow-professions.com/forever/weaponsmith-specialization; QuestieDB Forever
WF:AddGuide({
    key = "PROF-WEAPONSMITH-A", faction = "Alliance", pinOnly = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "weaponsmith", questName = "The Way of the Weaponsmith",
    levels = { 40, 60 }, ord = { EK = 1101, K = 1101 },
    title = "Blacksmithing: become a Weaponsmith",
    steps = {
        { t = "skill", untilq = { 5284, 82662 }, skill = 164, rank = 200, az = 1537, x = 52.55, y = 41.46, text = "Get Blacksmithing to 200 (you also need level 40)", tip = "The Way of the Weaponsmith is offered from Blacksmithing 200 and level 40." },
        { t = "goto", untilq = { 5284, 82662 }, az = 1537, x = 51.71, y = 41.41, text = "Talk to Myolor Sunderfury at the Great Forge and choose \"I wish to become a weaponsmith\"", tip = "Without this the quest is not offered. Weaponsmith and Armorsmith exclude each other." },
        { t = "accept", q = 5284, qs = { 5284, 82662 }, az = 1537, x = 50.33, y = 43.56, text = "Talk to Ironus Coldsteel and accept The Way of the Weaponsmith" },
        { t = "learn", forq = { 5284, 82662 }, recipe = "Moonsteel Broadsword", objText = "Moonsteel Broadsword", az = 33, x = 28.34, y = 75.46, text = "In Booty Bay: buy Plans: Moonsteel Broadsword from Zarena Cromwind and learn it (needs Blacksmithing 180)", tip = "Buying the weapons instead? Skip the recipe steps (Skip)." },
        { t = "learn", forq = { 5284, 82662 }, recipe = { "Big Black Mace", "Heavy Mithril Axe" }, az = 33, x = 28.99, y = 75.56, text = "In Booty Bay: learn Big Black Mace and Heavy Mithril Axe from Brikk Keencraft, the Master Blacksmith" },
        { t = "learn", forq = { 5284, 82662 }, recipe = "Massive Iron Axe", objText = "Massive Iron Axe", az = 33, x = 35.75, y = 10.66, text = "In Stranglethorn: buy Plans: Massive Iron Axe from Jaquilina Dramet at Nesingwary's camp (needs Blacksmithing 185)", tip = "Only a few are in stock at a time; if they are gone, they come back after a while." },
        { t = "do", q = 5284, qs = { 5284, 82662 }, az = 1537, x = 50.33, y = 43.56, text = "Make the 12 weapons and have them in your bags: 4 Moonsteel Broadsword, 4 Massive Iron Axe, 2 Heavy Mithril Axe, 2 Big Black Mace", tip = "Or buy the weapons: only having them in your bags counts. Materials for all 12: 56 Mithril Bar, 32 Steel Bar, 56 Iron Bar, 16 Gold Bar, 16 Heavy Grinding Stone, 4 Solid Grinding Stone, 12 Lesser Moonstone, 4 Citrine, 2 Black Pearl, 8 Shadowgem, 28 Heavy Leather, 4 Thick Leather, 16 Strong Flux (from the Blacksmithing supplies vendor by your trainer)." },
        { t = "turnin", q = 5284, qs = { 5284, 82662 }, az = 1537, x = 50.33, y = 43.56, text = "Hand the weapons to Ironus Coldsteel: you are a Weaponsmith", tip = "At Blacksmithing 250 and level 50 you can become a Master Axesmith, Hammersmith or Swordsmith: /wf prof axesmith, hammersmith or swordsmith." },
    },
})

-- Blacksmithing: become an Armorsmith (Alliance). Sources: wow-professions.com/forever/armorsmith-specialization; QuestieDB Forever
WF:AddGuide({
    key = "PROF-ARMORSMITH-A", faction = "Alliance", pinOnly = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "armorsmith", questName = "The Art of the Armorsmith",
    levels = { 40, 60 }, ord = { EK = 1102, K = 1102 },
    title = "Blacksmithing: become an Armorsmith",
    steps = {
        { t = "skill", untilq = { 5283, 85713 }, skill = 164, rank = 200, az = 1537, x = 52.55, y = 41.46, text = "Get Blacksmithing to 200 (you also need level 40)" },
        { t = "goto", untilq = { 5283, 85713 }, az = 1537, x = 51.71, y = 41.41, text = "Talk to Myolor Sunderfury at the Great Forge and choose \"I wish to become an armorsmith\"", tip = "Without this the quest is not offered. Weaponsmith and Armorsmith exclude each other." },
        { t = "accept", q = 5283, qs = { 5283, 85713 }, az = 1537, x = 49.96, y = 42.81, text = "Talk to Grumnus Steelshaper and accept The Art of the Armorsmith" },
        { t = "do", q = 5283, qs = { 5283, 85713 }, az = 1537, x = 49.96, y = 42.81, text = "Have 4 Ornate Mithril Helms, 2 Ornate Mithril Boots and 1 Ornate Mithril Breastplate in your bags", tip = "The plans come from the Mithril Order chain (/wf prof mithril). Or have someone make them, or buy them: only having them counts." },
        { t = "turnin", q = 5283, qs = { 5283, 85713 }, az = 1537, x = 49.96, y = 42.81, text = "Hand the armor to Grumnus Steelshaper: you are an Armorsmith" },
    },
})

-- Blacksmithing: the Mithril Order (Ornate Mithril plans) (Alliance). Sources: wow-professions.com/forever/armorsmith-specialization; QuestieDB Forever
WF:AddGuide({
    key = "PROF-MITHRIL-A", faction = "Alliance", pinOnly = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "mithril", questName = "The Mithril Order",
    levels = { 40, 60 }, ord = { EK = 1103, K = 1103 },
    title = "Blacksmithing: the Mithril Order (Ornate Mithril plans)",
    steps = {
        { t = "skill", untilq = { 2758, 80241, 2759, 2760 }, skill = 164, rank = 185, az = 1537, x = 52.55, y = 41.46, text = "Get Blacksmithing to 185 (you also need level 40)" },
        { t = "accept", q = 2758, qs = { 2758, 80241 }, az = 1519, x = 62.85, y = 36.81, text = "In Stormwind: accept The Origins of Smithing from Hank the Hammer" },
        { t = "do", q = 2758, qs = { 2758, 80241 }, az = 1519, x = 62.85, y = 36.81, text = "Make 6 Golden Scale Bracers" },
        { t = "turnin", q = 2758, qs = { 2758, 80241 }, az = 1519, x = 62.85, y = 36.81, text = "Bring the 6 Golden Scale Bracers to Hank the Hammer" },
        { t = "accept", q = 2759, qs = { 2759 }, az = 1519, x = 62.85, y = 36.81, text = "Accept In Search of Galvan from Hank the Hammer" },
        { t = "turnin", q = 2759, qs = { 2759 }, az = 33, x = 28.87, y = 75.42, text = "In Booty Bay: talk to McGavan, up the cave path behind the shops" },
        { t = "accept", q = 2760, qs = { 2760 }, az = 33, x = 28.87, y = 75.42, text = "Accept The Mithril Order from McGavan" },
        { t = "turnin", q = 2760, qs = { 2760 }, az = 33, x = 50.62, y = 20.48, text = "In Stranglethorn: find Galvan the Ancient" },
        { t = "accept", q = 2761, qs = { 2761 }, az = 33, x = 50.62, y = 20.48, text = "Accept Smelt On, Smelt Off" },
        { t = "accept", q = 2762, qs = { 2762 }, az = 33, x = 50.62, y = 20.48, text = "Accept The Great Silver Deceiver" },
        { t = "accept", q = 2763, qs = { 2763 }, az = 33, x = 50.62, y = 20.48, text = "Accept The Art of the Imbue" },
        { t = "turnin", q = 2761, qs = { 2761 }, az = 33, x = 50.62, y = 20.48, text = "Give Galvan 40 Mithril Bars and 40 Iron Bars (Plans: Ornate Mithril Pants)" },
        { t = "turnin", q = 2762, qs = { 2762 }, az = 33, x = 50.62, y = 20.48, text = "Give Galvan 40 Mithril Bars and 5 Truesilver Bars (Plans: Ornate Mithril Gloves)" },
        { t = "turnin", q = 2763, qs = { 2763 }, az = 33, x = 50.62, y = 20.48, text = "Give Galvan 40 Mithril Bars and 4 Citrines (Plans: Ornate Mithril Shoulders)" },
        { t = "accept", q = 2765, qs = { 2765 }, az = 33, x = 50.62, y = 20.48, text = "Accept Expert Blacksmith! from Galvan" },
        { t = "turnin", q = 2765, qs = { 2765 }, az = 33, x = 50.62, y = 20.48, text = "Claim your reward from Galvan" },
        { t = "accept", q = 2764, qs = { 2764 }, az = 33, x = 50.62, y = 20.48, text = "Accept Galvan's Finest Pupil", tip = "You need all three of Galvan's plans: finish all three before you leave him." },
        { t = "learn", forq = { 2771, 2772, 2773 }, recipe = { "Mithril Coif", "Heavy Mithril Boots", "Heavy Mithril Breastplate" }, az = 33, x = 28.99, y = 75.56, text = "In Booty Bay: learn Mithril Coif, Heavy Mithril Boots and Heavy Mithril Breastplate from Brikk Keencraft (Blacksmithing 210)" },
        { t = "turnin", q = 2764, qs = { 2764 }, az = 440, x = 51.41, y = 28.75, text = "In Gadgetzan: talk to Trenton Lighthammer by the forge" },
        { t = "accept", q = 2771, qs = { 2771 }, az = 440, x = 51.41, y = 28.75, text = "Accept A Good Head On Your Shoulders" },
        { t = "accept", q = 2772, qs = { 2772 }, az = 440, x = 51.41, y = 28.75, text = "Accept The World At Your Feet" },
        { t = "accept", q = 2773, qs = { 2773 }, az = 440, x = 51.41, y = 28.75, text = "Accept The Mithril Kid" },
        { t = "do", q = 2771, qs = { 2771 }, az = 440, x = 51.41, y = 28.75, text = "Make 2 Mithril Coifs and 1 Ornate Mithril Shoulders" },
        { t = "do", q = 2772, qs = { 2772 }, az = 440, x = 51.41, y = 28.75, text = "Make 2 Heavy Mithril Boots and 1 Ornate Mithril Pants" },
        { t = "do", q = 2773, qs = { 2773 }, az = 440, x = 51.41, y = 28.75, text = "Make 2 Heavy Mithril Breastplates and 1 Ornate Mithril Gloves" },
        { t = "turnin", q = 2771, qs = { 2771 }, az = 440, x = 51.41, y = 28.75, text = "Hand A Good Head On Your Shoulders to Trenton (Plans: Ornate Mithril Helm)" },
        { t = "turnin", q = 2772, qs = { 2772 }, az = 440, x = 51.41, y = 28.75, text = "Hand The World At Your Feet to Trenton (Plans: Ornate Mithril Boots)" },
        { t = "turnin", q = 2773, qs = { 2773 }, az = 440, x = 51.41, y = 28.75, text = "Hand The Mithril Kid to Trenton" },
        { t = "accept", q = 3321, qs = { 3321 }, az = 440, x = 51.41, y = 28.75, text = "Accept Did You Lose This? from Trenton" },
        { t = "do", q = 3321, qs = { 3321 }, az = 440, x = 51.41, y = 28.75, text = "Wait while Trenton finishes his work" },
        { t = "turnin", q = 3321, qs = { 3321 }, az = 440, x = 51.41, y = 28.75, text = "Talk to Trenton Lighthammer", tip = "With the Ornate Mithril plans you can make what The Art of the Armorsmith asks for: /wf prof armorsmith." },
    },
})

-- Blacksmithing: Master Axesmith (Snakestone of the Shadow Huntress) (Alliance). Sources: wow-professions.com/forever/weaponsmith-specialization; icy-veins.com; QuestieDB Forever
WF:AddGuide({
    key = "PROF-AXESMITH-A", faction = "Alliance", pinOnly = true, group = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "axesmith", questName = "Snakestone of the Shadow Huntress",
    levels = { 50, 60 }, ord = { EK = 1104, K = 1104 },
    title = "Blacksmithing: Master Axesmith (Snakestone of the Shadow Huntress)",
    steps = {
        { t = "skill", untilq = { 5306 }, skill = 164, rank = 250, az = 618, x = 61.3, y = 37.07, text = "Get Blacksmithing to 250 (you must be a Weaponsmith, and level 50)" },
        { t = "accept", q = 5306, qs = { 5306 }, az = 618, x = 61.3, y = 37.07, text = "In Everlook: accept Snakestone of the Shadow Huntress from Kilram" },
        { t = "do", q = 5306, qs = { 5306 }, az = 46, x = 29.4, y = 38.3, indoors = "Blackrock Spire", text = "In Lower Blackrock Spire: kill Shadow Hunter Vosh'gajin for Vosh'gajin's Snakestone" },
        { t = "turnin", q = 5306, qs = { 5306 }, az = 618, x = 61.3, y = 37.07, text = "In Everlook: bring it to Kilram" },
    },
})

-- Blacksmithing: Master Hammersmith (Sweet Serenity) (Alliance). Sources: wow-professions.com/forever/weaponsmith-specialization; icy-veins.com; QuestieDB Forever
WF:AddGuide({
    key = "PROF-HAMMERSMITH-A", faction = "Alliance", pinOnly = true, group = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "hammersmith", questName = "Sweet Serenity",
    levels = { 50, 60 }, ord = { EK = 1105, K = 1105 },
    title = "Blacksmithing: Master Hammersmith (Sweet Serenity)",
    steps = {
        { t = "skill", untilq = { 5305, 8869 }, skill = 164, rank = 250, az = 618, x = 61.33, y = 37.13, text = "Get Blacksmithing to 250 (you must be a Weaponsmith, and level 50)" },
        { t = "accept", q = 5305, qs = { 5305, 8869 }, az = 618, x = 61.33, y = 37.13, text = "In Everlook: accept Sweet Serenity from Lilith the Lithe" },
        { t = "do", q = 5305, qs = { 5305, 8869 }, az = 139, x = 26.52, y = 10.36, indoors = "Stratholme", text = "In Stratholme (main gate side): click the Blacksmithing Plans on the floor on the way to Cannon Master Willey, then kill the Crimson Hammersmith for his apron", tip = "He is an elite; clear the area first." },
        { t = "turnin", q = 5305, qs = { 5305, 8869 }, az = 618, x = 61.33, y = 37.13, text = "In Everlook: bring it to Lilith the Lithe" },
    },
})

-- Blacksmithing: Master Swordsmith (Corruption) (Alliance). Sources: wow-professions.com/forever/weaponsmith-specialization; icy-veins.com; QuestieDB Forever
WF:AddGuide({
    key = "PROF-SWORDSMITH-A", faction = "Alliance", pinOnly = true, group = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "swordsmith", questName = "Corruption",
    levels = { 50, 60 }, ord = { EK = 1106, K = 1106 },
    title = "Blacksmithing: Master Swordsmith (Corruption)",
    steps = {
        { t = "skill", untilq = { 5307 }, skill = 164, rank = 250, az = 618, x = 61.33, y = 37.19, text = "Get Blacksmithing to 250 (you must be a Weaponsmith, and level 50)" },
        { t = "accept", q = 5307, qs = { 5307 }, az = 618, x = 61.33, y = 37.19, text = "In Everlook: accept Corruption from Seril Scourgebane" },
        { t = "do", q = 5307, qs = { 5307 }, az = 139, x = 41.45, y = 17.74, indoors = "Stratholme", text = "In Stratholme (service entrance side): pick up the Blacksmithing Plans on the floor by Baroness Anastari's ziggurat, then kill the Black Guard Swordsmith for the Insignia of the Black Guard", tip = "He appears right by the plans: clear the area first." },
        { t = "turnin", q = 5307, qs = { 5307 }, az = 618, x = 61.33, y = 37.19, text = "In Everlook: bring it to Seril Scourgebane" },
    },
})

-- Blacksmithing: become a Weaponsmith (Horde). Sources: wow-professions.com/forever/weaponsmith-specialization; QuestieDB Forever
WF:AddGuide({
    key = "PROF-WEAPONSMITH-H", faction = "Horde", pinOnly = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "weaponsmith", questName = "The Way of the Weaponsmith",
    levels = { 40, 60 }, ord = { EK = 1107, K = 1107 },
    title = "Blacksmithing: become a Weaponsmith",
    steps = {
        { t = "skill", untilq = { 5302 }, skill = 164, rank = 200, az = 1637, x = 82.35, y = 22.97, text = "Get Blacksmithing to 200 (you also need level 40)", tip = "The Way of the Weaponsmith is offered from Blacksmithing 200 and level 40." },
        { t = "goto", untilq = { 5302 }, az = 1637, x = 79.96, y = 23.34, text = "Talk to Krathok Moltenfist in the Valley of Honor and choose \"I wish to become a weaponsmith\"", tip = "Without this the quest is not offered. Weaponsmith and Armorsmith exclude each other." },
        { t = "accept", q = 5302, qs = { 5302 }, az = 1637, x = 79.41, y = 23.74, text = "Talk to Borgosh Corebender and accept The Way of the Weaponsmith" },
        { t = "learn", forq = { 5302 }, recipe = "Heavy Mithril Axe", objText = "Heavy Mithril Axe", az = 1637, x = 82.35, y = 22.97, text = "Learn Heavy Mithril Axe from Saru Steelfury, the Artisan Blacksmith" },
        { t = "learn", forq = { 5302 }, recipe = "Massive Iron Axe", objText = "Massive Iron Axe", az = 33, x = 32.36, y = 27.95, text = "In Stranglethorn: buy Plans: Massive Iron Axe from Vharr at Grom'gol (needs Blacksmithing 185)", tip = "Only a few are in stock at a time; if they are gone, they come back after a while." },
        { t = "learn", forq = { 5302 }, recipe = "Moonsteel Broadsword", objText = "Moonsteel Broadsword", az = 33, x = 28.34, y = 75.46, text = "In Booty Bay: buy Plans: Moonsteel Broadsword from Zarena Cromwind and learn it (needs Blacksmithing 180)", tip = "Buying the weapons instead? Skip the recipe steps (Skip)." },
        { t = "learn", forq = { 5302 }, recipe = { "Big Black Mace" }, az = 33, x = 28.99, y = 75.56, text = "In Booty Bay: learn Big Black Mace from Brikk Keencraft, the Master Blacksmith" },
        { t = "do", q = 5302, qs = { 5302 }, az = 1637, x = 79.41, y = 23.74, text = "Make the 12 weapons and have them in your bags: 4 Moonsteel Broadsword, 4 Massive Iron Axe, 2 Heavy Mithril Axe, 2 Big Black Mace", tip = "Or buy the weapons: only having them in your bags counts. Materials for all 12: 56 Mithril Bar, 32 Steel Bar, 56 Iron Bar, 16 Gold Bar, 16 Heavy Grinding Stone, 4 Solid Grinding Stone, 12 Lesser Moonstone, 4 Citrine, 2 Black Pearl, 8 Shadowgem, 28 Heavy Leather, 4 Thick Leather, 16 Strong Flux (from the Blacksmithing supplies vendor by your trainer)." },
        { t = "turnin", q = 5302, qs = { 5302 }, az = 1637, x = 79.41, y = 23.74, text = "Hand the weapons to Borgosh Corebender: you are a Weaponsmith", tip = "At Blacksmithing 250 and level 50 you can become a Master Axesmith, Hammersmith or Swordsmith: /wf prof axesmith, hammersmith or swordsmith." },
    },
})

-- Blacksmithing: become an Armorsmith (Horde). Sources: wow-professions.com/forever/armorsmith-specialization; QuestieDB Forever
WF:AddGuide({
    key = "PROF-ARMORSMITH-H", faction = "Horde", pinOnly = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "armorsmith", questName = "The Art of the Armorsmith",
    levels = { 40, 60 }, ord = { EK = 1108, K = 1108 },
    title = "Blacksmithing: become an Armorsmith",
    steps = {
        { t = "skill", untilq = { 5301, 85712 }, skill = 164, rank = 200, az = 1637, x = 82.35, y = 22.97, text = "Get Blacksmithing to 200 (you also need level 40)" },
        { t = "goto", untilq = { 5301, 85712 }, az = 1637, x = 79.96, y = 23.34, text = "Talk to Krathok Moltenfist in the Valley of Honor and choose \"I wish to become an armorsmith\"", tip = "Without this the quest is not offered. Weaponsmith and Armorsmith exclude each other." },
        { t = "accept", q = 5301, qs = { 5301, 85712 }, az = 1637, x = 79.8, y = 24.06, text = "Talk to Okothos Ironrager and accept The Art of the Armorsmith" },
        { t = "do", q = 5301, qs = { 5301, 85712 }, az = 1637, x = 79.8, y = 24.06, text = "Have 4 Ornate Mithril Helms, 2 Ornate Mithril Boots and 1 Ornate Mithril Breastplate in your bags", tip = "The plans come from the Mithril Order chain (/wf prof mithril). Or have someone make them, or buy them: only having them counts." },
        { t = "turnin", q = 5301, qs = { 5301, 85712 }, az = 1637, x = 79.8, y = 24.06, text = "Hand the armor to Okothos Ironrager: you are an Armorsmith" },
    },
})

-- Blacksmithing: the Mithril Order (Ornate Mithril plans) (Horde). Sources: wow-professions.com/forever/armorsmith-specialization; QuestieDB Forever
WF:AddGuide({
    key = "PROF-MITHRIL-H", faction = "Horde", pinOnly = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "mithril", questName = "The Mithril Order",
    levels = { 40, 60 }, ord = { EK = 1109, K = 1109 },
    title = "Blacksmithing: the Mithril Order (Ornate Mithril plans)",
    steps = {
        { t = "skill", untilq = { 2756, 2757, 2760 }, skill = 164, rank = 185, az = 1637, x = 82.35, y = 22.97, text = "Get Blacksmithing to 185 (you also need level 40)" },
        { t = "accept", q = 2756, qs = { 2756 }, az = 1637, x = 80.94, y = 23.32, text = "Accept The Old Ways from Aturk the Anvil" },
        { t = "do", q = 2756, qs = { 2756 }, az = 1637, x = 80.94, y = 23.32, text = "Make 4 Steel Breastplates and 4 Steel Plate Helms" },
        { t = "turnin", q = 2756, qs = { 2756 }, az = 1637, x = 80.94, y = 23.32, text = "Bring them to Aturk the Anvil" },
        { t = "accept", q = 2757, qs = { 2757 }, az = 1637, x = 80.45, y = 23.52, text = "Accept Booty Bay or Bust! from Ox" },
        { t = "turnin", q = 2757, qs = { 2757 }, az = 33, x = 28.87, y = 75.42, text = "In Booty Bay: talk to McGavan, up the cave path behind the shops" },
        { t = "accept", q = 2760, qs = { 2760 }, az = 33, x = 28.87, y = 75.42, text = "Accept The Mithril Order from McGavan" },
        { t = "turnin", q = 2760, qs = { 2760 }, az = 33, x = 50.62, y = 20.48, text = "In Stranglethorn: find Galvan the Ancient" },
        { t = "accept", q = 2761, qs = { 2761 }, az = 33, x = 50.62, y = 20.48, text = "Accept Smelt On, Smelt Off" },
        { t = "accept", q = 2762, qs = { 2762 }, az = 33, x = 50.62, y = 20.48, text = "Accept The Great Silver Deceiver" },
        { t = "accept", q = 2763, qs = { 2763 }, az = 33, x = 50.62, y = 20.48, text = "Accept The Art of the Imbue" },
        { t = "turnin", q = 2761, qs = { 2761 }, az = 33, x = 50.62, y = 20.48, text = "Give Galvan 40 Mithril Bars and 40 Iron Bars (Plans: Ornate Mithril Pants)" },
        { t = "turnin", q = 2762, qs = { 2762 }, az = 33, x = 50.62, y = 20.48, text = "Give Galvan 40 Mithril Bars and 5 Truesilver Bars (Plans: Ornate Mithril Gloves)" },
        { t = "turnin", q = 2763, qs = { 2763 }, az = 33, x = 50.62, y = 20.48, text = "Give Galvan 40 Mithril Bars and 4 Citrines (Plans: Ornate Mithril Shoulders)" },
        { t = "accept", q = 2765, qs = { 2765 }, az = 33, x = 50.62, y = 20.48, text = "Accept Expert Blacksmith! from Galvan" },
        { t = "turnin", q = 2765, qs = { 2765 }, az = 33, x = 50.62, y = 20.48, text = "Claim your reward from Galvan" },
        { t = "accept", q = 2764, qs = { 2764 }, az = 33, x = 50.62, y = 20.48, text = "Accept Galvan's Finest Pupil", tip = "You need all three of Galvan's plans: finish all three before you leave him." },
        { t = "learn", forq = { 2771, 2772, 2773 }, recipe = { "Mithril Coif", "Heavy Mithril Boots", "Heavy Mithril Breastplate" }, az = 33, x = 28.99, y = 75.56, text = "In Booty Bay: learn Mithril Coif, Heavy Mithril Boots and Heavy Mithril Breastplate from Brikk Keencraft (Blacksmithing 210)" },
        { t = "turnin", q = 2764, qs = { 2764 }, az = 440, x = 51.41, y = 28.75, text = "In Gadgetzan: talk to Trenton Lighthammer by the forge" },
        { t = "accept", q = 2771, qs = { 2771 }, az = 440, x = 51.41, y = 28.75, text = "Accept A Good Head On Your Shoulders" },
        { t = "accept", q = 2772, qs = { 2772 }, az = 440, x = 51.41, y = 28.75, text = "Accept The World At Your Feet" },
        { t = "accept", q = 2773, qs = { 2773 }, az = 440, x = 51.41, y = 28.75, text = "Accept The Mithril Kid" },
        { t = "do", q = 2771, qs = { 2771 }, az = 440, x = 51.41, y = 28.75, text = "Make 2 Mithril Coifs and 1 Ornate Mithril Shoulders" },
        { t = "do", q = 2772, qs = { 2772 }, az = 440, x = 51.41, y = 28.75, text = "Make 2 Heavy Mithril Boots and 1 Ornate Mithril Pants" },
        { t = "do", q = 2773, qs = { 2773 }, az = 440, x = 51.41, y = 28.75, text = "Make 2 Heavy Mithril Breastplates and 1 Ornate Mithril Gloves" },
        { t = "turnin", q = 2771, qs = { 2771 }, az = 440, x = 51.41, y = 28.75, text = "Hand A Good Head On Your Shoulders to Trenton (Plans: Ornate Mithril Helm)" },
        { t = "turnin", q = 2772, qs = { 2772 }, az = 440, x = 51.41, y = 28.75, text = "Hand The World At Your Feet to Trenton (Plans: Ornate Mithril Boots)" },
        { t = "turnin", q = 2773, qs = { 2773 }, az = 440, x = 51.41, y = 28.75, text = "Hand The Mithril Kid to Trenton" },
        { t = "accept", q = 3321, qs = { 3321 }, az = 440, x = 51.41, y = 28.75, text = "Accept Did You Lose This? from Trenton" },
        { t = "do", q = 3321, qs = { 3321 }, az = 440, x = 51.41, y = 28.75, text = "Wait while Trenton finishes his work" },
        { t = "turnin", q = 3321, qs = { 3321 }, az = 440, x = 51.41, y = 28.75, text = "Talk to Trenton Lighthammer", tip = "With the Ornate Mithril plans you can make what The Art of the Armorsmith asks for: /wf prof armorsmith." },
    },
})

-- Blacksmithing: Master Axesmith (Snakestone of the Shadow Huntress) (Horde). Sources: wow-professions.com/forever/weaponsmith-specialization; icy-veins.com; QuestieDB Forever
WF:AddGuide({
    key = "PROF-AXESMITH-H", faction = "Horde", pinOnly = true, group = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "axesmith", questName = "Snakestone of the Shadow Huntress",
    levels = { 50, 60 }, ord = { EK = 1110, K = 1110 },
    title = "Blacksmithing: Master Axesmith (Snakestone of the Shadow Huntress)",
    steps = {
        { t = "skill", untilq = { 5306 }, skill = 164, rank = 250, az = 618, x = 61.3, y = 37.07, text = "Get Blacksmithing to 250 (you must be a Weaponsmith, and level 50)" },
        { t = "accept", q = 5306, qs = { 5306 }, az = 618, x = 61.3, y = 37.07, text = "In Everlook: accept Snakestone of the Shadow Huntress from Kilram" },
        { t = "do", q = 5306, qs = { 5306 }, az = 51, x = 34.8, y = 85.3, indoors = "Blackrock Spire", text = "In Lower Blackrock Spire: kill Shadow Hunter Vosh'gajin for Vosh'gajin's Snakestone" },
        { t = "turnin", q = 5306, qs = { 5306 }, az = 618, x = 61.3, y = 37.07, text = "In Everlook: bring it to Kilram" },
    },
})

-- Blacksmithing: Master Hammersmith (Sweet Serenity) (Horde). Sources: wow-professions.com/forever/weaponsmith-specialization; icy-veins.com; QuestieDB Forever
WF:AddGuide({
    key = "PROF-HAMMERSMITH-H", faction = "Horde", pinOnly = true, group = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "hammersmith", questName = "Sweet Serenity",
    levels = { 50, 60 }, ord = { EK = 1111, K = 1111 },
    title = "Blacksmithing: Master Hammersmith (Sweet Serenity)",
    steps = {
        { t = "skill", untilq = { 5305, 8869 }, skill = 164, rank = 250, az = 618, x = 61.33, y = 37.13, text = "Get Blacksmithing to 250 (you must be a Weaponsmith, and level 50)" },
        { t = "accept", q = 5305, qs = { 5305, 8869 }, az = 618, x = 61.33, y = 37.13, text = "In Everlook: accept Sweet Serenity from Lilith the Lithe" },
        { t = "do", q = 5305, qs = { 5305, 8869 }, az = 139, x = 26.52, y = 10.36, indoors = "Stratholme", text = "In Stratholme (main gate side): click the Blacksmithing Plans on the floor on the way to Cannon Master Willey, then kill the Crimson Hammersmith for his apron", tip = "He is an elite; clear the area first." },
        { t = "turnin", q = 5305, qs = { 5305, 8869 }, az = 618, x = 61.33, y = 37.13, text = "In Everlook: bring it to Lilith the Lithe" },
    },
})

-- Blacksmithing: Master Swordsmith (Corruption) (Horde). Sources: wow-professions.com/forever/weaponsmith-specialization; icy-veins.com; QuestieDB Forever
WF:AddGuide({
    key = "PROF-SWORDSMITH-H", faction = "Horde", pinOnly = true, group = true,
    prof = "Blacksmithing", profSkill = 164, profWord = "swordsmith", questName = "Corruption",
    levels = { 50, 60 }, ord = { EK = 1112, K = 1112 },
    title = "Blacksmithing: Master Swordsmith (Corruption)",
    steps = {
        { t = "skill", untilq = { 5307 }, skill = 164, rank = 250, az = 618, x = 61.33, y = 37.19, text = "Get Blacksmithing to 250 (you must be a Weaponsmith, and level 50)" },
        { t = "accept", q = 5307, qs = { 5307 }, az = 618, x = 61.33, y = 37.19, text = "In Everlook: accept Corruption from Seril Scourgebane" },
        { t = "do", q = 5307, qs = { 5307 }, az = 139, x = 41.45, y = 17.74, indoors = "Stratholme", text = "In Stratholme (service entrance side): pick up the Blacksmithing Plans on the floor by Baroness Anastari's ziggurat, then kill the Black Guard Swordsmith for the Insignia of the Black Guard", tip = "He appears right by the plans: clear the area first." },
        { t = "turnin", q = 5307, qs = { 5307 }, az = 618, x = 61.33, y = 37.19, text = "In Everlook: bring it to Seril Scourgebane" },
    },
})

-- Engineering: become a Gnomish Engineer (Alliance). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-GNOME-A", faction = "Alliance", pinOnly = true,
    prof = "Engineering", profSkill = 202, profWord = "gnome", questName = "Gnome Engineering",
    levels = { 30, 60 }, ord = { EK = 1113, K = 1113 },
    title = "Engineering: become a Gnomish Engineer",
    steps = {
        { t = "skill", untilq = { 3632, 3630, 3634, 3640, 3641 }, skill = 202, rank = 200, az = 1537, x = 68.46, y = 43.54, text = "Get Engineering to 200 (you also need level 30)" },
        { t = "accept", q = 3632, qs = { 3632, 3630, 3634 }, az = 1537, x = 68.46, y = 43.54, text = "In Ironforge: accept Gnome Engineering from Springspindle Fizzlegear" },
        { t = "turnin", q = 3632, qs = { 3632, 3630, 3634 }, az = 1537, x = 69.55, y = 50.33, text = "Bring the Manual of Engineering Disciplines to Tinkmaster Overspark" },
        { t = "accept", q = 3640, qs = { 3640 }, az = 1537, x = 69.55, y = 50.33, text = "Accept The Pledge of Secrecy from Tinkmaster Overspark", tip = "Gnome and Goblin Engineering exclude each other: signing the pledge is the choice." },
        { t = "do", q = 3640, qs = { 3640 }, az = 1537, x = 69.55, y = 50.33, text = "Right-click the Pledge of Secrecy in your bags" },
        { t = "turnin", q = 3640, qs = { 3640 }, az = 1537, x = 69.55, y = 50.33, text = "Talk to Tinkmaster Overspark again" },
        { t = "accept", q = 3641, qs = { 3641 }, az = 1537, x = 69.55, y = 50.33, text = "Accept Show Your Work" },
        { t = "do", q = 3641, qs = { 3641 }, az = 1537, x = 69.55, y = 50.33, text = "Make (or buy) 6 Mithril Tubes, an Accurate Scope and 2 Advanced Target Dummies" },
        { t = "turnin", q = 3641, qs = { 3641 }, az = 1537, x = 69.55, y = 50.33, text = "Bring them to Tinkmaster Overspark" },
    },
})

-- Engineering: become a Goblin Engineer (Alliance). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-GOBLIN-A", faction = "Alliance", pinOnly = true,
    prof = "Engineering", profSkill = 202, profWord = "goblin", questName = "Goblin Engineering",
    levels = { 30, 60 }, ord = { EK = 1114, K = 1114 },
    title = "Engineering: become a Goblin Engineer",
    steps = {
        { t = "skill", untilq = { 3629, 4181, 3633, 3638, 3639 }, skill = 202, rank = 200, az = 1537, x = 68.46, y = 43.54, text = "Get Engineering to 200 (you also need level 30)" },
        { t = "accept", q = 3629, qs = { 3629, 4181, 3633 }, az = 1537, x = 68.46, y = 43.54, text = "In Ironforge: accept Goblin Engineering from Springspindle Fizzlegear" },
        { t = "turnin", q = 3629, qs = { 3629, 4181, 3633 }, az = 440, x = 52.48, y = 27.33, text = "Bring the Manual of Engineering Disciplines to Nixx Sprocketspring" },
        { t = "accept", q = 3638, qs = { 3638 }, az = 440, x = 52.48, y = 27.33, text = "Accept The Pledge of Secrecy from Nixx Sprocketspring", tip = "Gnome and Goblin Engineering exclude each other: signing the pledge is the choice." },
        { t = "do", q = 3638, qs = { 3638 }, az = 440, x = 52.48, y = 27.33, text = "Right-click the Pledge of Secrecy in your bags" },
        { t = "turnin", q = 3638, qs = { 3638 }, az = 440, x = 52.48, y = 27.33, text = "Talk to Nixx Sprocketspring again" },
        { t = "accept", q = 3639, qs = { 3639 }, az = 440, x = 52.48, y = 27.33, text = "Accept Show Your Work" },
        { t = "do", q = 3639, qs = { 3639 }, az = 440, x = 52.48, y = 27.33, text = "Make (or buy) 20 Big Iron Bombs, 20 Solid Dynamite and 5 Explosive Sheep" },
        { t = "turnin", q = 3639, qs = { 3639 }, az = 440, x = 52.48, y = 27.33, text = "Bring them to Nixx Sprocketspring" },
    },
})

-- Engineering: become a Gnomish Engineer (Horde). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-GNOME-H", faction = "Horde", pinOnly = true,
    prof = "Engineering", profSkill = 202, profWord = "gnome", questName = "Gnome Engineering",
    levels = { 30, 60 }, ord = { EK = 1115, K = 1115 },
    title = "Engineering: become a Gnomish Engineer",
    steps = {
        { t = "skill", untilq = { 3637, 3635, 3642, 3643 }, skill = 202, rank = 200, az = 17, x = 62.67, y = 36.31, text = "Get Engineering to 200 (you also need level 30)" },
        { t = "accept", q = 3637, qs = { 3637, 3635 }, az = 17, x = 62.67, y = 36.31, text = "In Ratchet: accept Gnome Engineering from Tinkerwiz" },
        { t = "turnin", q = 3637, qs = { 3637, 3635 }, az = 33, x = 28.36, y = 76.35, text = "Bring the Manual of Engineering Disciplines to Oglethorpe Obnoticus" },
        { t = "accept", q = 3642, qs = { 3642 }, az = 33, x = 28.36, y = 76.35, text = "Accept The Pledge of Secrecy from Oglethorpe Obnoticus", tip = "Gnome and Goblin Engineering exclude each other: signing the pledge is the choice." },
        { t = "do", q = 3642, qs = { 3642 }, az = 33, x = 28.36, y = 76.35, text = "Right-click the Pledge of Secrecy in your bags" },
        { t = "turnin", q = 3642, qs = { 3642 }, az = 33, x = 28.36, y = 76.35, text = "Talk to Oglethorpe Obnoticus again" },
        { t = "accept", q = 3643, qs = { 3643 }, az = 33, x = 28.36, y = 76.35, text = "Accept Show Your Work" },
        { t = "do", q = 3643, qs = { 3643 }, az = 33, x = 28.36, y = 76.35, text = "Make (or buy) 6 Mithril Tubes, an Accurate Scope and 2 Advanced Target Dummies" },
        { t = "turnin", q = 3643, qs = { 3643 }, az = 33, x = 28.36, y = 76.35, text = "Bring them to Oglethorpe Obnoticus" },
    },
})

-- Engineering: become a Goblin Engineer (Horde). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-GOBLIN-H", faction = "Horde", pinOnly = true,
    prof = "Engineering", profSkill = 202, profWord = "goblin", questName = "Goblin Engineering",
    levels = { 30, 60 }, ord = { EK = 1116, K = 1116 },
    title = "Engineering: become a Goblin Engineer",
    steps = {
        { t = "skill", untilq = { 3633, 3526, 3638, 3639 }, skill = 202, rank = 200, az = 17, x = 62.67, y = 36.31, text = "Get Engineering to 200 (you also need level 30)" },
        { t = "accept", q = 3633, qs = { 3633, 3526 }, az = 17, x = 62.67, y = 36.31, text = "In Ratchet: accept Goblin Engineering from Tinkerwiz" },
        { t = "turnin", q = 3633, qs = { 3633, 3526 }, az = 440, x = 52.48, y = 27.33, text = "Bring the Manual of Engineering Disciplines to Nixx Sprocketspring" },
        { t = "accept", q = 3638, qs = { 3638 }, az = 440, x = 52.48, y = 27.33, text = "Accept The Pledge of Secrecy from Nixx Sprocketspring", tip = "Gnome and Goblin Engineering exclude each other: signing the pledge is the choice." },
        { t = "do", q = 3638, qs = { 3638 }, az = 440, x = 52.48, y = 27.33, text = "Right-click the Pledge of Secrecy in your bags" },
        { t = "turnin", q = 3638, qs = { 3638 }, az = 440, x = 52.48, y = 27.33, text = "Talk to Nixx Sprocketspring again" },
        { t = "accept", q = 3639, qs = { 3639 }, az = 440, x = 52.48, y = 27.33, text = "Accept Show Your Work" },
        { t = "do", q = 3639, qs = { 3639 }, az = 440, x = 52.48, y = 27.33, text = "Make (or buy) 20 Big Iron Bombs, 20 Solid Dynamite and 5 Explosive Sheep" },
        { t = "turnin", q = 3639, qs = { 3639 }, az = 440, x = 52.48, y = 27.33, text = "Bring them to Nixx Sprocketspring" },
    },
})

-- Leatherworking: Dragonscale Leatherworking (Alliance). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-DRAGONSCALE-A", faction = "Alliance", pinOnly = true,
    prof = "Leatherworking", profSkill = 165, profWord = "dragonscale", questName = "Dragonscale Leatherworking",
    levels = { 40, 60 }, ord = { EK = 1117, K = 1117 },
    title = "Leatherworking: Dragonscale Leatherworking",
    steps = {
        { t = "skill", untilq = { 5141 }, skill = 165, rank = 225, az = 16, x = 37.59, y = 65.42, text = "Get Leatherworking to 225 (you also need level 40)" },
        { t = "accept", q = 5141, qs = { 5141 }, az = 16, x = 37.59, y = 65.42, text = "Accept Dragonscale Leatherworking from Peter Galen", tip = "Dragonscale, Elemental and Tribal Leatherworking exclude each other." },
        { t = "do", q = 5141, qs = { 5141 }, az = 16, x = 37.59, y = 65.42, text = "Bring 2 Tough Scorpid Breastplates, 2 Tough Scorpid Gloves and 10 Worn Dragonscales" },
        { t = "turnin", q = 5141, qs = { 5141 }, az = 16, x = 37.59, y = 65.42, text = "Hand in Dragonscale Leatherworking" },
    },
})

-- Leatherworking: Elemental Leatherworking (Alliance). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-ELEMENTAL-A", faction = "Alliance", pinOnly = true,
    prof = "Leatherworking", profSkill = 165, profWord = "elemental", questName = "Elemental Leatherworking",
    levels = { 40, 60 }, ord = { EK = 1118, K = 1118 },
    title = "Leatherworking: Elemental Leatherworking",
    steps = {
        { t = "skill", untilq = { 5144 }, skill = 165, rank = 225, az = 51, x = 63.56, y = 75.97, text = "Get Leatherworking to 225 (you also need level 40)" },
        { t = "accept", q = 5144, qs = { 5144 }, az = 51, x = 63.56, y = 75.97, text = "Accept Elemental Leatherworking from Sarah Tanner", tip = "Dragonscale, Elemental and Tribal Leatherworking exclude each other." },
        { t = "do", q = 5144, qs = { 5144 }, az = 51, x = 63.56, y = 75.97, text = "Bring 2 Heart of Fire, 2 Globe of Water, 2 Core of Earth and 2 Breath of Wind" },
        { t = "turnin", q = 5144, qs = { 5144 }, az = 51, x = 63.56, y = 75.97, text = "Hand in Elemental Leatherworking" },
    },
})

-- Leatherworking: Tribal Leatherworking (Alliance). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-TRIBAL-A", faction = "Alliance", pinOnly = true,
    prof = "Leatherworking", profSkill = 165, profWord = "tribal", questName = "Tribal Leatherworking",
    levels = { 40, 60 }, ord = { EK = 1119, K = 1119 },
    title = "Leatherworking: Tribal Leatherworking",
    steps = {
        { t = "skill", untilq = { 2847, 2848, 2849, 2850, 2851, 2852, 2853, 5143 }, skill = 165, rank = 225, az = 357, x = 30.63, y = 42.71, text = "Get Leatherworking to 225 (you also need level 40)" },
        { t = "accept", q = 2847, qs = { 2847 }, az = 357, x = 30.63, y = 42.71, text = "In Feralas: accept Wild Leather Armor from Pratt McGrubben in Feathermoon Stronghold" },
        { t = "do", q = 2847, qs = { 2847 }, az = 357, x = 30.63, y = 42.71, text = "Have 10 Thick Leather" },
        { t = "turnin", q = 2847, qs = { 2847 }, az = 357, x = 30.63, y = 42.71, text = "Hand in Wild Leather Armor" },
        { t = "accept", q = 2848, qs = { 2848 }, az = 357, x = 30.63, y = 42.71, text = "Accept Wild Leather Shoulders" },
        { t = "do", q = 2848, qs = { 2848 }, az = 357, x = 30.63, y = 42.71, text = "Bring 6 Thick Armor Kits and a Wildvine" },
        { t = "turnin", q = 2848, qs = { 2848 }, az = 357, x = 30.63, y = 42.71, text = "Hand in Wild Leather Shoulders" },
        { t = "accept", q = 2849, qs = { 2849 }, az = 357, x = 30.63, y = 42.71, text = "Accept Wild Leather Vest" },
        { t = "do", q = 2849, qs = { 2849 }, az = 357, x = 30.63, y = 42.71, text = "Bring 2 Turtle Scale Breastplates, 2 Turtle Scale Gloves, and a Wildvine" },
        { t = "turnin", q = 2849, qs = { 2849 }, az = 357, x = 30.63, y = 42.71, text = "Hand in Wild Leather Vest" },
        { t = "accept", q = 2850, qs = { 2850 }, az = 357, x = 30.63, y = 42.71, text = "Accept Wild Leather Helmet" },
        { t = "do", q = 2850, qs = { 2850 }, az = 357, x = 30.63, y = 42.71, text = "Bring 2 Nightscape Tunics, 2 Nightscape Headbands, and a Wildvine" },
        { t = "turnin", q = 2850, qs = { 2850 }, az = 357, x = 30.63, y = 42.71, text = "Hand in Wild Leather Helmet" },
        { t = "accept", q = 2851, qs = { 2851 }, az = 357, x = 30.63, y = 42.71, text = "Accept Wild Leather Boots" },
        { t = "do", q = 2851, qs = { 2851 }, az = 357, x = 30.63, y = 42.71, text = "Bring 2 Nightscape Pants, 2 Nightscape Boots, and 2 Wildvines" },
        { t = "turnin", q = 2851, qs = { 2851 }, az = 357, x = 30.63, y = 42.71, text = "Hand in Wild Leather Boots" },
        { t = "accept", q = 2852, qs = { 2852 }, az = 357, x = 30.63, y = 42.71, text = "Accept Wild Leather Leggings" },
        { t = "do", q = 2852, qs = { 2852 }, az = 357, x = 30.63, y = 42.71, text = "Bring 2 Turtle Scale Helms, 2 Turtle Scale Bracers, and 2 Wildvines" },
        { t = "turnin", q = 2852, qs = { 2852 }, az = 357, x = 30.63, y = 42.71, text = "Hand in Wild Leather Leggings" },
        { t = "accept", q = 2853, qs = { 2853 }, az = 357, x = 30.63, y = 42.71, text = "Accept Master of the Wild Leather" },
        { t = "turnin", q = 2853, qs = { 2853 }, az = 1657, x = 64.43, y = 21.54, text = "Give the letter to Telonis in Darnassus" },
        { t = "accept", q = 5143, qs = { 5143 }, az = 357, x = 89.42, y = 46.55, text = "Accept Tribal Leatherworking from Caryssia Moonhunter", tip = "Dragonscale, Elemental and Tribal Leatherworking exclude each other." },
        { t = "do", q = 5143, qs = { 5143 }, az = 357, x = 89.42, y = 46.55, text = "Bring a Wild Leather Vest and a Wild Leather Helmet" },
        { t = "turnin", q = 5143, qs = { 5143 }, az = 357, x = 89.42, y = 46.55, text = "Hand in Tribal Leatherworking" },
    },
})

-- Leatherworking: Dragonscale Leatherworking (Horde). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-DRAGONSCALE-H", faction = "Horde", pinOnly = true,
    prof = "Leatherworking", profSkill = 165, profWord = "dragonscale", questName = "Dragonscale Leatherworking",
    levels = { 40, 60 }, ord = { EK = 1120, K = 1120 },
    title = "Leatherworking: Dragonscale Leatherworking",
    steps = {
        { t = "skill", untilq = { 5145 }, skill = 165, rank = 225, az = 3, x = 62.7, y = 57.4, text = "Get Leatherworking to 225 (you also need level 40)" },
        { t = "accept", q = 5145, qs = { 5145 }, az = 3, x = 62.7, y = 57.4, text = "Accept Dragonscale Leatherworking from Thorkaf Dragoneye", tip = "Dragonscale, Elemental and Tribal Leatherworking exclude each other." },
        { t = "do", q = 5145, qs = { 5145 }, az = 3, x = 62.7, y = 57.4, text = "Bring 2 Tough Scorpid Breastplates, 2 Tough Scorpid Gloves and 10 Worn Dragonscales" },
        { t = "turnin", q = 5145, qs = { 5145 }, az = 3, x = 62.7, y = 57.4, text = "Hand in Dragonscale Leatherworking" },
    },
})

-- Leatherworking: Elemental Leatherworking (Horde). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-ELEMENTAL-H", faction = "Horde", pinOnly = true,
    prof = "Leatherworking", profSkill = 165, profWord = "elemental", questName = "Elemental Leatherworking",
    levels = { 40, 60 }, ord = { EK = 1121, K = 1121 },
    title = "Leatherworking: Elemental Leatherworking",
    steps = {
        { t = "skill", untilq = { 5146 }, skill = 165, rank = 225, az = 45, x = 28.27, y = 45.09, text = "Get Leatherworking to 225 (you also need level 40)" },
        { t = "accept", q = 5146, qs = { 5146 }, az = 45, x = 28.27, y = 45.09, text = "Accept Elemental Leatherworking from Brumn Winterhoof", tip = "Dragonscale, Elemental and Tribal Leatherworking exclude each other." },
        { t = "do", q = 5146, qs = { 5146 }, az = 45, x = 28.27, y = 45.09, text = "Bring 2 Heart of Fire, 2 Globe of Water, 2 Core of Earth and 2 Breath of Wind" },
        { t = "turnin", q = 5146, qs = { 5146 }, az = 45, x = 28.27, y = 45.09, text = "Hand in Elemental Leatherworking" },
    },
})

-- Leatherworking: Tribal Leatherworking (Horde). Sources: QuestieDB Forever
WF:AddGuide({
    key = "PROF-TRIBAL-H", faction = "Horde", pinOnly = true,
    prof = "Leatherworking", profSkill = 165, profWord = "tribal", questName = "Tribal Leatherworking",
    levels = { 40, 60 }, ord = { EK = 1122, K = 1122 },
    title = "Leatherworking: Tribal Leatherworking",
    steps = {
        { t = "skill", untilq = { 2854, 2855, 2856, 2857, 2858, 2859, 2860, 5148 }, skill = 165, rank = 225, az = 357, x = 74.43, y = 42.91, text = "Get Leatherworking to 225 (you also need level 40)" },
        { t = "accept", q = 2854, qs = { 2854 }, az = 357, x = 74.43, y = 42.91, text = "In Feralas: accept Wild Leather Armor from Jangdor Swiftstrider in Camp Mojache" },
        { t = "do", q = 2854, qs = { 2854 }, az = 357, x = 74.43, y = 42.91, text = "Have 10 Thick Leather" },
        { t = "turnin", q = 2854, qs = { 2854 }, az = 357, x = 74.43, y = 42.91, text = "Hand in Wild Leather Armor" },
        { t = "accept", q = 2855, qs = { 2855 }, az = 357, x = 74.43, y = 42.91, text = "Accept Wild Leather Shoulders" },
        { t = "do", q = 2855, qs = { 2855 }, az = 357, x = 74.43, y = 42.91, text = "Bring 6 Thick Armor Kits and a Wildvine" },
        { t = "turnin", q = 2855, qs = { 2855 }, az = 357, x = 74.43, y = 42.91, text = "Hand in Wild Leather Shoulders" },
        { t = "accept", q = 2856, qs = { 2856 }, az = 357, x = 74.43, y = 42.91, text = "Accept Wild Leather Vest" },
        { t = "do", q = 2856, qs = { 2856 }, az = 357, x = 74.43, y = 42.91, text = "Bring 2 Turtle Scale Breastplates, 2 Turtle Scale Gloves, and a Wildvine" },
        { t = "turnin", q = 2856, qs = { 2856 }, az = 357, x = 74.43, y = 42.91, text = "Hand in Wild Leather Vest" },
        { t = "accept", q = 2857, qs = { 2857 }, az = 357, x = 74.43, y = 42.91, text = "Accept Wild Leather Helmet" },
        { t = "do", q = 2857, qs = { 2857 }, az = 357, x = 74.43, y = 42.91, text = "Bring 2 Nightscape Tunics, 2 Nightscape Headbands, and a Wildvine" },
        { t = "turnin", q = 2857, qs = { 2857 }, az = 357, x = 74.43, y = 42.91, text = "Hand in Wild Leather Helmet" },
        { t = "accept", q = 2858, qs = { 2858 }, az = 357, x = 74.43, y = 42.91, text = "Accept Wild Leather Boots" },
        { t = "do", q = 2858, qs = { 2858 }, az = 357, x = 74.43, y = 42.91, text = "Bring 2 Nightscape Pants, 2 Nightscape Boots, and 2 Wildvines" },
        { t = "turnin", q = 2858, qs = { 2858 }, az = 357, x = 74.43, y = 42.91, text = "Hand in Wild Leather Boots" },
        { t = "accept", q = 2859, qs = { 2859 }, az = 357, x = 74.43, y = 42.91, text = "Accept Wild Leather Leggings" },
        { t = "do", q = 2859, qs = { 2859 }, az = 357, x = 74.43, y = 42.91, text = "Bring 2 Turtle Scale Helms, 2 Turtle Scale Bracers, and 2 Wildvines" },
        { t = "turnin", q = 2859, qs = { 2859 }, az = 357, x = 74.43, y = 42.91, text = "Hand in Wild Leather Leggings" },
        { t = "accept", q = 2860, qs = { 2860 }, az = 357, x = 74.43, y = 42.91, text = "Accept Master of the Wild Leather" },
        { t = "turnin", q = 2860, qs = { 2860 }, az = 1638, x = 41.5, y = 42.57, text = "Give the letter to Una in Thunder Bluff" },
        { t = "accept", q = 5148, qs = { 5148 }, az = 33, x = 36.55, y = 34.09, text = "Accept Tribal Leatherworking from Se'Jib", tip = "Dragonscale, Elemental and Tribal Leatherworking exclude each other." },
        { t = "do", q = 5148, qs = { 5148 }, az = 33, x = 36.55, y = 34.09, text = "Bring a Wild Leather Vest and a Wild Leather Helmet" },
        { t = "turnin", q = 5148, qs = { 5148 }, az = 33, x = 36.55, y = 34.09, text = "Hand in Tribal Leatherworking" },
    },
})

-- First Aid: Triage (to 300) (Alliance). Sources: warcraft.wiki.gg Triage/Artisan First Aid quest guide; QuestieDB Forever
WF:AddGuide({
    key = "PROF-TRIAGE-A", faction = "Alliance", pinOnly = true,
    prof = "First Aid", profSkill = 129, profWord = "triage", questName = "Triage",
    levels = { 35, 60 }, ord = { EK = 1123, K = 1123 },
    title = "First Aid: Triage (to 300)",
    steps = {
        { t = "skill", untilq = { 6625, 6624 }, skill = 129, rank = 225, az = 1537, x = 55.09, y = 58.26, text = "Get First Aid to 225 (you also need level 35)" },
        { t = "accept", q = 6625, qs = { 6625 }, az = 1537, x = 55.09, y = 58.26, text = "Accept Alliance Trauma from Nissa Firestone" },
        { t = "turnin", q = 6625, qs = { 6625 }, az = 15, x = 67.76, y = 48.97, text = "Talk to Doctor Gustaf VanHowzen in Theramore" },
        { t = "accept", q = 6624, qs = { 6624 }, az = 15, x = 67.76, y = 48.97, text = "Accept Triage: you get the Triage Bandages" },
        { t = "do", q = 6624, qs = { 6624 }, az = 15, x = 67.76, y = 48.97, text = "Save 15 patients before 6 die: critically injured first, then badly injured, then injured", tip = "Put the Triage Bandages on an action button and stand between the beds so you reach every patient without moving." },
        { t = "turnin", q = 6624, qs = { 6624 }, az = 15, x = 67.76, y = 48.97, text = "Hand in Triage: First Aid can go to 300" },
    },
})

-- First Aid: Triage (to 300) (Horde). Sources: warcraft.wiki.gg Triage/Artisan First Aid quest guide; QuestieDB Forever
WF:AddGuide({
    key = "PROF-TRIAGE-H", faction = "Horde", pinOnly = true,
    prof = "First Aid", profSkill = 129, profWord = "triage", questName = "Triage",
    levels = { 35, 60 }, ord = { EK = 1124, K = 1124 },
    title = "First Aid: Triage (to 300)",
    steps = {
        { t = "skill", untilq = { 6623, 6622 }, skill = 129, rank = 225, az = 1637, x = 34.18, y = 84.58, text = "Get First Aid to 225 (you also need level 35)" },
        { t = "accept", q = 6623, qs = { 6623 }, az = 1637, x = 34.18, y = 84.58, text = "Accept Horde Trauma from Arnok" },
        { t = "turnin", q = 6623, qs = { 6623 }, az = 45, x = 73.41, y = 36.89, text = "Talk to Doctor Gregory Victor in Hammerfall" },
        { t = "accept", q = 6622, qs = { 6622 }, az = 45, x = 73.41, y = 36.89, text = "Accept Triage: you get the Triage Bandages" },
        { t = "do", q = 6622, qs = { 6622 }, az = 45, x = 73.41, y = 36.89, text = "Save 15 patients before 6 die: critically injured first, then badly injured, then injured", tip = "Put the Triage Bandages on an action button and stand between the beds so you reach every patient without moving." },
        { t = "turnin", q = 6622, qs = { 6622 }, az = 45, x = 73.41, y = 36.89, text = "Hand in Triage: First Aid can go to 300" },
    },
})

-- Fishing: Nat Pagle (to 300) (Alliance). Sources: warcraft.wiki.gg Nat Pagle, Angler Extreme; QuestieDB Forever
WF:AddGuide({
    key = "PROF-FISHING-A", faction = "Alliance", pinOnly = true,
    prof = "Fishing", profSkill = 356, profWord = "fishing", questName = "Nat Pagle, Angler Extreme",
    levels = { 35, 60 }, ord = { EK = 1125, K = 1125 },
    title = "Fishing: Nat Pagle (to 300)",
    steps = {
        { t = "skill", untilq = { 6609, 6607 }, skill = 356, rank = 225, az = 1537, x = 48.07, y = 6.91, text = "Get Fishing to 225 (you also need level 35)" },
        { t = "accept", q = 6609, qs = { 6609 }, az = 1537, x = 48.07, y = 6.91, text = "Accept I Got Nothin' Left! from Grimnur Stonebrand" },
        { t = "turnin", q = 6609, qs = { 6609 }, az = 15, x = 58.61, y = 60.06, text = "In Dustwallow Marsh: find Nat Pagle on the little island south of Theramore" },
        { t = "accept", q = 6607, qs = { 6607 }, az = 15, x = 58.61, y = 60.06, text = "Accept Nat Pagle, Angler Extreme" },
        { t = "do", q = 6607, qs = { 6607 }, objText = "Misty Reed Mahi Mahi", az = 8, x = 93, y = 40, text = "In the Swamp of Sorrows: fish a Misty Reed Mahi Mahi from the Misty Reed Strand", tip = "The zone label by your minimap must show the strand's name. A lure helps." },
        { t = "do", q = 6607, qs = { 6607 }, objText = "Savage Coast Blue Sailfin", az = 33, x = 33, y = 32, text = "In Stranglethorn: fish a Savage Coast Blue Sailfin on the Savage Coast" },
        { t = "do", q = 6607, qs = { 6607 }, objText = "Sar'theris Striker", az = 405, x = 25, y = 77, text = "In Desolace: fish a Sar'theris Striker on the Sar'theris Strand" },
        { t = "do", q = 6607, qs = { 6607 }, objText = "Feralas Ahi", az = 357, x = 62, y = 51, text = "In Feralas: fish a Feralas Ahi in the Verdantis River", tip = "Only in the Verdantis River, west of Camp Mojache: check the label by your minimap." },
        { t = "turnin", q = 6607, qs = { 6607 }, az = 15, x = 58.61, y = 60.06, text = "Bring the four fish to Nat Pagle: Fishing can go to 300" },
    },
})

-- Fishing: Nat Pagle (to 300) (Horde). Sources: warcraft.wiki.gg Nat Pagle, Angler Extreme; QuestieDB Forever
WF:AddGuide({
    key = "PROF-FISHING-H", faction = "Horde", pinOnly = true,
    prof = "Fishing", profSkill = 356, profWord = "fishing", questName = "Nat Pagle, Angler Extreme",
    levels = { 35, 60 }, ord = { EK = 1126, K = 1126 },
    title = "Fishing: Nat Pagle (to 300)",
    steps = {
        { t = "skill", untilq = { 6608, 6607 }, skill = 356, rank = 225, az = 1637, x = 69.8, y = 29.21, text = "Get Fishing to 225 (you also need level 35)" },
        { t = "accept", q = 6608, qs = { 6608 }, az = 1637, x = 69.8, y = 29.21, text = "Accept You Too Good. from Lumak" },
        { t = "turnin", q = 6608, qs = { 6608 }, az = 15, x = 58.61, y = 60.06, text = "In Dustwallow Marsh: find Nat Pagle on the little island south of Theramore" },
        { t = "accept", q = 6607, qs = { 6607 }, az = 15, x = 58.61, y = 60.06, text = "Accept Nat Pagle, Angler Extreme" },
        { t = "do", q = 6607, qs = { 6607 }, objText = "Misty Reed Mahi Mahi", az = 8, x = 93, y = 40, text = "In the Swamp of Sorrows: fish a Misty Reed Mahi Mahi from the Misty Reed Strand", tip = "The zone label by your minimap must show the strand's name. A lure helps." },
        { t = "do", q = 6607, qs = { 6607 }, objText = "Savage Coast Blue Sailfin", az = 33, x = 33, y = 32, text = "In Stranglethorn: fish a Savage Coast Blue Sailfin on the Savage Coast" },
        { t = "do", q = 6607, qs = { 6607 }, objText = "Sar'theris Striker", az = 405, x = 25, y = 77, text = "In Desolace: fish a Sar'theris Striker on the Sar'theris Strand" },
        { t = "do", q = 6607, qs = { 6607 }, objText = "Feralas Ahi", az = 357, x = 62, y = 51, text = "In Feralas: fish a Feralas Ahi in the Verdantis River", tip = "Only in the Verdantis River, west of Camp Mojache: check the label by your minimap." },
        { t = "turnin", q = 6607, qs = { 6607 }, az = 15, x = 58.61, y = 60.06, text = "Bring the four fish to Nat Pagle: Fishing can go to 300" },
    },
})

-- Cooking: Clamlette Surprise (to 300) (Alliance). Sources: classicdb.ch quest 6610; wowpedia Zesty Clam Meat; QuestieDB Forever
WF:AddGuide({
    key = "PROF-COOKING-A", faction = "Alliance", pinOnly = true,
    prof = "Cooking", profSkill = 185, profWord = "cooking", questName = "Clamlette Surprise",
    levels = { 35, 60 }, ord = { EK = 1127, K = 1127 },
    title = "Cooking: Clamlette Surprise (to 300)",
    steps = {
        { t = "skill", untilq = { 6612, 6610 }, skill = 185, rank = 225, az = 1537, x = 60.08, y = 36.43, text = "Get Cooking to 225 (you also need level 35)" },
        { t = "accept", q = 6612, qs = { 6612 }, az = 1537, x = 60.08, y = 36.43, text = "Accept I Know A Guy... from Daryl Riknussun" },
        { t = "turnin", q = 6612, qs = { 6612 }, az = 440, x = 52.63, y = 28.11, text = "In Gadgetzan: talk to Dirge Quikcleave" },
        { t = "accept", q = 6610, qs = { 6610 }, az = 440, x = 52.63, y = 28.11, text = "Accept Clamlette Surprise" },
        { t = "do", q = 6610, qs = { 6610 }, objText = "Giant Egg", az = 440, x = 47.32, y = 45.72, text = "In Tanaris: get Giant Eggs from the Rocs", tip = "Any big bird of the right level drops them too." },
        { t = "do", q = 6610, qs = { 6610 }, objText = "Zesty Clam Meat", az = 8, x = 90.99, y = 71.2, text = "In the Swamp of Sorrows: get Zesty Clam Meat from Big-mouth Clams (murlocs and crabs on the east coast)", tip = "Open the clams: the meat is inside." },
        { t = "do", q = 6610, qs = { 6610 }, objText = "Alterac Swiss", az = 15, x = 68.17, y = 47.35, text = "In Theramore: buy Alterac Swiss from Dwane Wertle" },
        { t = "turnin", q = 6610, qs = { 6610 }, az = 440, x = 52.63, y = 28.11, text = "Bring it all to Dirge Quikcleave: Cooking can go to 300" },
    },
})

-- Cooking: Clamlette Surprise (to 300) (Horde). Sources: classicdb.ch quest 6610; wowpedia Zesty Clam Meat; QuestieDB Forever
WF:AddGuide({
    key = "PROF-COOKING-H", faction = "Horde", pinOnly = true,
    prof = "Cooking", profSkill = 185, profWord = "cooking", questName = "Clamlette Surprise",
    levels = { 35, 60 }, ord = { EK = 1128, K = 1128 },
    title = "Cooking: Clamlette Surprise (to 300)",
    steps = {
        { t = "skill", untilq = { 6611, 6610 }, skill = 185, rank = 225, az = 1637, x = 57.4, y = 53.96, text = "Get Cooking to 225 (you also need level 35)" },
        { t = "accept", q = 6611, qs = { 6611 }, az = 1637, x = 57.4, y = 53.96, text = "Accept To Gadgetzan You Go! from Zamja" },
        { t = "turnin", q = 6611, qs = { 6611 }, az = 440, x = 52.63, y = 28.11, text = "In Gadgetzan: talk to Dirge Quikcleave" },
        { t = "accept", q = 6610, qs = { 6610 }, az = 440, x = 52.63, y = 28.11, text = "Accept Clamlette Surprise" },
        { t = "do", q = 6610, qs = { 6610 }, objText = "Giant Egg", az = 440, x = 47.32, y = 45.72, text = "In Tanaris: get Giant Eggs from the Rocs", tip = "Any big bird of the right level drops them too." },
        { t = "do", q = 6610, qs = { 6610 }, objText = "Zesty Clam Meat", az = 8, x = 90.99, y = 71.2, text = "In the Swamp of Sorrows: get Zesty Clam Meat from Big-mouth Clams (murlocs and crabs on the east coast)", tip = "Open the clams: the meat is inside." },
        { t = "do", q = 6610, qs = { 6610 }, objText = "Alterac Swiss", az = 440, x = 52.63, y = 28.11, text = "Get the Alterac Swiss (Auction House, or a cheese vendor)" },
        { t = "turnin", q = 6610, qs = { 6610 }, az = 440, x = 52.63, y = 28.11, text = "Bring it all to Dirge Quikcleave: Cooking can go to 300" },
    },
})

