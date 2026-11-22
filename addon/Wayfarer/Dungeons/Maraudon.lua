-- Maraudon walkthrough.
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
    steps = {
        { h = "Before you go in",
            text = "Three ways in from the outer caves: orange crystals on the right, purple crystals on the left, and the middle gate (needs the Scepter of Celebras). Orange and purple each end at Celebras, then everyone continues to the falls. A full clear does both.",
            tips = {
                "Purple approach: stay on the upper level. Do not jump down or take ramps going down.",
                "Take Legends of Maraudon from Cavindra in the outer caves if you want the Scepter.",
                "This follows you by area name and boss kills. If it falls behind, use > (Shift-click > jumps a section).",
            } },

        -- Orange side ------------------------------------------------------
        { h = "Orange side: the way to Noxxion", sub = "Foulspore Cavern",
            text = "One path, no real forks. Tank leads; everyone else waits until each pull is settled on the tank.",
            tips = {
                "Creeping Sludge (green slimes) hit very hard in melee but crawl. Let ranged kill or kite them; do not stand and trade blows.",
                "Celebrian Dryad packs roam fast. Look for them before every pull and wait for them to pass, or pull them back to you first.",
            },
            quests = { [7041] = "Vyletongue Corruption: use the filled vial on the Vylestem Vines (the pool you fill it at is outside the portal)." } },
        { boss = "Noxxion",
            text = "Halfway through, standing in an orange lake. Level 48 elemental.",
            tips = {
                "Tank: pull him out of the water onto land so the group can fight on dry ground.",
                "Uppercut knocks the tank back: keep clear ground behind you, not another pack.",
                "Toxic Volley poisons the whole group: healer be ready for it.",
                "He splits into small elementals. Kill them quickly, one at a time, and he reforms.",
            },
            quests = { [7044] = "Legends of Maraudon: loot the Celebrian Rod from Noxxion." } },
        { h = "Orange side: on to Razorlash",
            text = "Keep following the tunnels. Razorlash waits in a small cave near the end of this side. More sludge pulls on the way: same handling as before." },
        { boss = "Razorlash",
            text = "Optional. Level 48 plant, a plain tank fight that hits the tank hard.",
            tips = {
                "Tank: face him away from the group. He cleaves.",
                "Puncture is a 10 second bleed on top of his hits: healer watch whoever has it.",
                "Melee behind him, ranged at full range.",
            } },

        -- Purple side ------------------------------------------------------
        { h = "Purple side: the way to Vyletongue", sub = "The Wicked Grotto",
            text = "Mostly one path; the side forks are dead ends. Lord Vyletongue is near the end.",
            tips = {
                "Packs mix weak and strong enemies. Burn the weak ones down first with area damage, then focus the strong ones.",
                "Parts of the route run along high ground with enemies below. Stay well back from the edge: one slip pulls a long train up to you.",
                "A warlock's Banish is strong here, most of this side is demons.",
            },
            quests = { [7070] = "Shadowshard Fragments: collect 10 Shadowshard Fragments." } },
        { boss = "Lord Vyletongue",
            text = "Level 47 demon with stealthed guards around him; two come with him when pulled.",
            tips = {
                "Everyone stack in melee range on the tank. At range he uses Multi-Shot.",
                "When he Blinks away, re-stack on him, or duck behind a corner so he has to walk back to you.",
                "Smoke Bomb stuns the group briefly. Tank: hold both guards the whole time.",
                "Kill Vyletongue first, then the guards. Crowd control a guard if you can.",
                "Do not chase him into packs you have not pulled.",
            },
            quests = { [7044] = "Legends of Maraudon: loot the Celebrian Diamond from Lord Vyletongue." } },

        -- Where the sides join ----------------------------------------------
        { h = "Poison Falls: where the two sides meet", sub = "Poison Falls",
            text = "Both sides come out at the top of Poison Falls. Celebras the Cursed is here.",
            tips = {
                "The rare Meshlok the Harvester sometimes patrols the top of the falls. He looks like the ordinary mobs around him: check before you walk past.",
                "Creeping Sludge show up again on the way: keep them at range.",
            } },
        { boss = "Celebras the Cursed",
            text = "Level 49 keeper of the grove with treant guards.",
            tips = {
                "Kill Celebras, not the treants. Every treant you kill, he summons another.",
                "Tank holds the treants and the boss where they stand; crowd control treants if you have it.",
                "Interrupt his Wrath casts and dispel Entangling Roots.",
                "Once he dies the leftover treants are easy.",
            },
            quests = {
                [7044] = "Legends of Maraudon: with the Rod and the Diamond, talk to Celebras the Redeemed, who appears after the fight.",
                [7046] = "The Scepter of Celebras: stay with Celebras the Redeemed while he makes the scepter.",
            } },

        -- Inner Maraudon -----------------------------------------------------
        { h = "Earth Song Falls: the climb", sub = "Earth Song Falls",
            text = "Go through the cave opening ahead and follow the path to a ramp going up. The first ramp leads off toward Tinkerer Gizlock (saved for later). Take the second ramp up to a bridge.",
            tips = {
                "Subterranean Diemetradon spam a wide silence that also stops Taunt. Tank: build a solid lead before anyone else touches them. A silenced healer here is how groups wipe.",
                "Primordial Behemoth: nothing clever, but lots of health, armour and damage. Use a defensive cooldown on the tank.",
                "Watch for hydra and earth elemental patrols before each pull.",
            },
            quests = { [93404] = "Rot and Regret: recover a Vial of Earth Song Water (the quest data gives no exact spot; the name points at this area)." } },
        { h = "Earth Song Falls: the fork after the bridge",
            text = "Across the bridge the way splits. Right climbs a spiral ramp to Landslide at the highest point. Left goes to Princess Theradras. Do Landslide first, then come back." },
        { boss = "Landslide",
            text = "Level 50 giant at the top of the spiral ramp. He looks like the Primordial Behemoths nearby.",
            tips = {
                "Tank: fight with your back against a wall. Knock Away throws you.",
                "Around half health he stuns the group for several seconds and Theradrim Shardlings appear.",
                "Keep damage on Landslide. The shardlings vanish when he dies; just keep them off the healer.",
                "Healer and ranged: full range, out of the knockback.",
            } },
        { h = "Earth Song Falls: to the Princess",
            text = "Back down and take the left way to Princess Theradras's platform.",
            tips = {
                "Pull the stone guardians outside her chamber one at a time.",
                "Clear everything near the platform first. Her fear sends people running.",
            } },
        { boss = "Princess Theradras",
            text = "Final boss, level 51, and the hardest fight in here.",
            tips = {
                "Tank: fight her at the back of the platform so the group has room to spread out.",
                "Repulsive Gaze is a fear and can drop your threat. Warrior: Berserker Rage. Tremor Totem and Fear Ward also answer it.",
                "Dust Field is a damaging pushback around her. Ranged and healer at maximum range; melee step out and back in.",
                "Tank: stand between her and whichever ranged player is highest on threat, so you can taunt before she reaches them.",
                "She throws Boulders at players. Do not hit the neutral turtles with area attacks.",
            },
            quests = {
                [7065] = "Corruption of Earth and Seed: she is the kill.",
                [7066] = "Seed of Life comes from Zaetar's Spirit, who appears once she is dead.",
            } },
        { boss = "Rotgrip",
            text = "Optional. A crocolisk in the water under the Princess's platform. Everyone jumps down together.",
            tips = {
                "Clear the hydras out of the water before you engage him.",
                "Tank goes first and faces him away. Pull him to the surface or the shore if you can.",
                "Puncture and Fatal Bite bleed the tank hard: healer keep them topped up; save a cooldown for the end.",
                "He hits cloth wearers very hard. Water breathing helps if the fight stays under water.",
            } },
        { boss = "Tinkerer Gizlock",
            text = "Optional. From the pool, swim to the side opposite the Princess and follow the ramp up onto a ledge into his chamber.",
            tips = {
                "Tank: face him away from the group. Goblin Dragon Gun is a fire blast in front of him.",
                "Everyone else stack close behind him so he does not turn to Shoot people at range.",
                "Bomb damages players other than the tank: healer watch the group.",
            } },
        { h = "Done",
            text = "There is no quick walk out. Use your hearthstone or a mage portal.",
            tips = { "Hand-ins: Centaur Pariah, Willow, Nijel's Point, Woodwyrd in Shen'dralas, then Theramore." } },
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
