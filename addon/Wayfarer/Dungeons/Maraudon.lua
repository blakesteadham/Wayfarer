-- Maraudon walkthrough.
-- Area names and boss events confirmed from the owner's run on 22 Nov 2026:
-- Foulspore Cavern, The Noxious Hollow, Poison Falls, The Wicked Grotto,
-- Vyletongue Seat, Earth Song Falls, Zaetar's Grave; every boss sent an
-- encounter event. Unit names are secret inside the instance, so the
-- target notes below cannot show there (kept for clients where they can).
-- Sources (read 22 Nov 2026): wow.gg Maraudon guide for WoW Forever; Warcraft
-- Tavern Forever Maraudon guide; Icy Veins Classic guides for the Orange,
-- Purple and Inner wings. Those guides note Forever shows no boss changes so
-- far and are themselves based on the Classic layout. Mob names and levels
-- are from the Forever quest data. Only what those sources state is written
-- here: where they say nothing about a stretch of trash, neither does this.
local _, WF = ...

WF:AddDungeon({
    key = "maraudon",
    name = "Maraudon",
    names = { "Maraudon" },
    levels = { 46, 55 },
    -- Kept to short bullets on purpose: this is read mid-pull.
    steps = {
        { h = "Before you go in",
            text = "Open the map (M) for the boss route.",
            tips = {
                "Orange: right. Purple: left.",
                "Purple outside: stay on the upper level.",
                "< > steps this. Shift-click jumps a section.",
            } },

        -- Orange side ------------------------------------------------------
        { h = "Orange side: to Noxxion", sub = "Foulspore Cavern", wing = true,
            text = "One path. Tank leads.",
            tips = {
                "Sludge: kill at range, do not melee it.",
                "Dryad patrols: let them pass first.",
            },
            quests = { [7041] = "Use the filled vial on the Vylestem Vines." } },
        { boss = "Noxxion", sub = "The Noxious Hollow",
            tips = {
                "Pull him out of the water.",
                "Kill the small slimes when he splits.",
                "Poison hits everyone: heal through it.",
                "Tank: keep clear ground behind you.",
            },
            quests = { [7044] = "Loot the Celebrian Rod." } },
        { h = "Orange side: to Razorlash",
            text = "Follow the tunnels to a small cave.",
            tips = { "More sludge: range it." } },
        { boss = "Razorlash",
            tips = {
                "Face him away from the group.",
                "Heal the bleed.",
                "Melee behind, ranged far.",
            } },

        -- Purple side ------------------------------------------------------
        { h = "Purple side: to Vyletongue", sub = "The Wicked Grotto", wing = true,
            text = "One path. Side forks are dead ends.",
            tips = {
                "AoE the weak mobs, then the strong.",
                "Stay back from ledges.",
            },
            quests = { [7070] = "Collect 10 Shadowshard Fragments." } },
        { boss = "Lord Vyletongue", sub = "Vyletongue Seat",
            tips = {
                "Everyone stack on the tank.",
                "Re-stack when he Blinks.",
                "Kill boss, then adds.",
                "Tank holds both adds.",
            },
            quests = { [7044] = "Loot the Celebrian Diamond." } },

        -- Where the sides join ----------------------------------------------
        { h = "Poison Falls", sub = "Poison Falls", wing = true,
            text = "Both sides meet here.",
            tips = {
                "Check for the rare, Meshlok.",
                "Sludge again: range it.",
            } },
        { boss = "Celebras the Cursed",
            tips = {
                "Kill boss, leave the treants.",
                "Interrupt Wrath.",
                "Dispel roots.",
            },
            quests = {
                [7044] = "Talk to Celebras the Redeemed after the fight.",
                [7046] = "Stay with Celebras the Redeemed for the scepter.",
            } },

        -- Inner Maraudon -----------------------------------------------------
        { h = "Earth Song Falls: the climb", sub = "Earth Song Falls", wing = true,
            text = "Second ramp up, to the bridge.",
            tips = {
                "Diemetradon silence: tank first, healer far.",
                "Behemoth: tank cooldown.",
                "Watch for patrols.",
            } },
        { h = "Earth Song Falls: the fork",
            tips = {
                "Right: spiral ramp to Landslide.",
                "Left: the Princess.",
            } },
        { boss = "Landslide",
            tips = {
                "Tank: back to a wall.",
                "Stay on boss, ignore adds.",
                "Group stun near half health.",
            } },
        { h = "To the Princess",
            tips = {
                "Pull stone guardians one at a time.",
                "Clear around her platform first.",
            } },
        { boss = "Princess Theradras", sub = "Zaetar's Grave",
            tips = {
                "Tank her at the back of the platform.",
                "Fear: Berserker Rage or Tremor Totem.",
                "Ranged and healer at max range.",
                "Do not AoE the turtles.",
            },
            quests = {
                [7065] = "She is the kill.",
                [7066] = "Talk to Zaetar's Spirit after.",
            } },
        { boss = "Rotgrip",
            text = "In the water under her platform.",
            tips = {
                "Clear hydras first.",
                "Face him away.",
                "Heavy bleed on the tank.",
            } },
        { boss = "Tinkerer Gizlock",
            text = "Across the pool, up the ramp.",
            tips = {
                "Face him away: fire cone.",
                "Others stack behind him.",
                "Heal the bomb damage.",
            } },
        { h = "Done",
            text = "Hearth or mage portal out.",
            tips = { "Rot and Regret: back to Woodwyrd." } },
    },
    -- Shown when you target or mouse over one of these.
    mobs = {
        ["Creeping Sludge"] = "Hits very hard in melee, moves slowly. Kill or kite it at range.",
        ["Celebrian Dryad"] = "Fast roaming pack. Let it pass or pull it back before your next pull.",
        ["Subterranean Diemetradon"] = "Wide silence that stops Taunt. Tank keeps firm threat; healer stays far back.",
        ["Primordial Behemoth"] = "High health, armour and damage. Use a defensive cooldown. Landslide looks like these.",
        ["Meshlok the Harvester"] = "Rare boss. War Stomp stuns nearby players: ranged spread out at full range.",
        ["Theradrim Guardian"] = "Pull these one at a time.",
        ["Thessala Hydra"] = "Clear these out of the water before fighting Rotgrip.",
        ["Noxxion"] = "Pull onto land. Kill the small elementals when he splits.",
        ["Razorlash"] = "Face away from the group: he cleaves. Puncture is a bleed.",
        ["Lord Vyletongue"] = "Stack on the tank. Re-stack when he Blinks. Boss first, then guards.",
        ["Celebras the Cursed"] = "Kill him, not the treants. Interrupt Wrath.",
        ["Landslide"] = "Back to a wall. Ignore the shardlings; they vanish when he dies.",
        ["Princess Theradras"] = "Back of the platform. Fear: Berserker Rage. Ranged at maximum range.",
        ["Rotgrip"] = "Clear hydras first. Heavy bleeds on the tank.",
        ["Tinkerer Gizlock"] = "Face away: fire blast in front. Others stack behind him.",
    },
})
