# Mount Hyjal, both factions. Planned by hand on 2026-12-05.
#
# Sources checked (the dataset alone gets this zone wrong):
#   * outof.games quest list for the zone (230 entries; which are elite)
#   * Leprestore "Mount Hyjal leveling guide 55-60" (hub order, the Moonglade
#     detour, wreck positions for Violence Into Verdure, elite warnings)
#   * Leprestore / Icy Veins / epiccarry on the way in (Darkwhisper Gorge, the
#     shrouding potion) and the two flight paths
#   * ConquestCapped "Barkskin Burrow reputation" (you start hostile; which
#     quests exist, slow drops, where the Deadwood camps are)
#   * warcraft.wiki.gg pages for the Ketharas chain (order, which are elite)
#
# How the zone lies. You enter in the south-east (the hermit Ketharas). The
# road runs west along the south (ancients' outpost with the first flight
# path, then the Curious Crow and Felblood Scar), reaches the furbolgs in the
# south-west, turns north (Elderwild camps, Mourning's Rest, the Cradle of
# Tranquility), then east through Dae'gun to the Summit of Eternity (second
# flight path, the inn). A middle road joins the Cradle to the Shrine of
# Aviana and Kaylaena's workshop above the foothills.
#
# Decisions, and why:
#   * Start at Ketharas. The generated chapter never met him: he has a second
#     position in Felwood in the data and the generator threw his quests out.
#   * The Moonglade trip is done early, straight after Felblood Scar. It
#     opens the Wild Gods chain (about 20 quests), whose stops lie along the
#     rest of the loop. Left for later it means a second lap of the zone.
#   * The furbolgs: Brerufa first (you start hostile), then everything from
#     the burrow at once; its northern errands are done on the swing through
#     Mourning's Rest and handed in on one return.
#   * Elite quests are in, marked, at the place they belong. Nothing that is
#     not elite depends on them being done.
#   * Slow drops (Burrow Beetles, Wicked Wisdom) are "while you're here"
#     only: never a step you are sent to.
#   * Elite quests (marked elite=True) are in the plan in their place but the
#     addon only routes them for a player who has ticked "I have a group":
#     every public route says to group for them (wow-pro.com, polestar.guide,
#     raiddex.com, expcarry.com on Celastrus the Bitter and The Dying
#     Ancients). Blake, solo at 56, was walked to Celastrus on 2026-12-05.
#   * Sunderbark does not stand in the field: The Dying Ancients has you
#     strike the Corrupted Tree by the corrupted pool (63.2, 74.1; quest text
#     and the top Wowhead comment on quest 92959) and he comes to you.
#   * Meet the Elders has two objectives the dataset does not list ("Elder
#     Pinespeaker met", "Elder Mistpaw met": Wowhead quest 91697, whose top
#     comment puts both at the campfire, 21.7, 79.2). Without a step for
#     them its hand-in stayed hidden and the route moved on to the next
#     pick-up.
#   * The order here is the order you get. The addon no longer brings a
#     nearby pick-up or hand-in forward (2026-12-05: standing at Brerufa it
#     showed the burrow's pick-ups, and the Barkskin attack you until her
#     quest is handed in). So every hub's pick-ups must be listed where you
#     want them taken.
#   * The burrow gives its quests in batches as your standing rises, and the
#     dataset has no standing on any of them. What is known: you start
#     Hostile; Balance Through Strength takes you to Unfriendly (wow-pro and
#     expcarry reputation guides); Of Friend and Fur appears at Unfriendly
#     (bald.gg, from player reports); Meet the Elders opens Barkbound
#     Blessings, Deal Dread to Deadwood and Windswept Wards (top Wowhead
#     comment on quest 91697). What is not known: when the others open. A
#     Wowhead comment on the Barkskin Satchel says each new standing opens
#     another batch; a player says Wicked Wisdom needs Neutral; Blake was not
#     offered Shatter the Stonewatchers at Unfriendly (2026-12-05). So the
#     rest are asked for once, in a row, and dropped if not offered.
#     UPDATE the same evening, from the addon's record of Blake's game at
#     Unfriendly (after Meet the Elders): Elder Mistpaw offered Deal Dread to
#     Deadwood and Barkskin Beginnings; Thobon Sapclaw Windswept Wards; Suma
#     Mossmane Barkbound Blessings. Elder Mistpaw did not offer Shatter the
#     Stonewatchers or Deeproar Down, Elder Pinespeaker neither Mystic Mix
#     nor Wicked Wisdom: those four are held until Neutral in
#     Guides/Tuning.lua. Fennar Mossmane and Dala Fairmaw were not asked.
#     Reaching Neutral takes about 1,700 reputation more than the Unfriendly
#     quests give, which is a dozen bead hand-ins: not something a levelling
#     route should ask for, so nothing later in the plan depends on it.
#   * Beads for Brerufa cannot be picked up: her window goes straight to the
#     hand-in. Its steps are cut in Guides/Tuning.lua (kept here so that step
#     numbers do not move under a player's skips).
#   * Quests the route leaves out are listed in Guides/Tuning.lua
#     (WF:AddLeave) so the automation does not take them: Windswept Wards
#     was auto-accepted and sat in the log with no steps.
#     The addon drops a pick-up its NPC does not offer (WF:SeeOffers) and
#     looks again when a standing rises (WF:StandingCheck, faction 2747).
#     Their work and hand-in steps further on only show for quests in the
#     log. When the saved file shows what each furbolg offered at which
#     standing (db.offers), write it here and order the section by it.
#   * The Veteran of the Third War (Anywhere But Here) walks. The dataset has
#     one point for him, as for nearly every NPC in this zone; the Icy Veins
#     database lists a dozen along a line from 19.1, 61.3 to about 26.6,
#     54.1. Blake stood at the single point and he was not there
#     (2026-12-05). The step says so and gives the line. The other givers
#     ahead were checked the same way (Kala'th, Marrosis, Renalard,
#     Galvinquam, Shalla'kal, Jereman): one spot each in every source.
#   * Sacred Refreshment: the gourd is filled at 41.5, 45.0, the waterfall by
#     the old bridge (wow-pro's route lists the objective there), not beside
#     Galvinquam. So his quest is taken on the way east, filled at the
#     bridge and handed in on the way back.
#   * Kits and Cats: the kittens' places are in kovarel.com's quest page
#     (Solstice 38.5, 47.3; Brie around 41.9, 35.8; Whisperfur 26.8, 61.9).
#     Each has a step where the route already passes.
#   * Left out, with reasons:
#       - bring-me crafted goods (Back to the Grind, Now We're Cooking,
#         Itching for a Fixing, Threading a Solution, Leather for Inclement
#         Weather): nothing on the route supplies the items
#       - trips to other continents or far zones (Belle's Ring part 2, A
#         Shaw Deal, Lifted by Legacy / Wake Memories / Praise and what
#         follows, Red Bag Blues, Bookin' it Back, the Sawyer and Wrap Return
#         errands for the Horde)
#       - Windswept Wards and the second Water of Hyjal: picked up at the
#         burrow, done at the far side of the zone, handed in at the burrow
#       - Cleansing Winds and its two follow-ups: given at the Summit, half
#         of it drops in the far south-west
#       - Blind Vengeance, Gathering Storm, Rubble Rummage and after: a ride
#         back across Dae'gun for each
#       - Burrow Bonding (reach Friendly): the quests end about 800 short
HY, WS, MG = 616, 618, 493

ENTRY = dict(az=616, fps=[(616, 55.01, 82.74), (616, 68.71, 46.8)])
KETH = (73.34, 81.88)

PLAN = [
    # ===== the way in =====================================================
    GO(WS, 59.8, 74.3, "Ride south from Everlook to the mouth of Darkwhisper Gorge", r=70, entry=ENTRY,
       tip="The gorge is the only way in and its demons are elite. Drink a Potion of Winterspring Shrouding (Evie "
           "Whirlbrew's quest in Everlook) before you reach them, keep to the road and do not fight. It comes out in "
           "the Tainted Foothills, the south-east corner of Mount Hyjal."),

    # ===== 1. Tainted Foothills: the hermit Ketharas =======================
    T(91952, carried=True),
    A(95568), A(95569),
    A(94479, text="Pick up the Loose Cog"),
    D(95569), D(95568),
    only('A', [T(92842, carried=True), A(96833)]),
    only('H', [T(97319, carried=True), A(96830, carry=True)]),
    T(95568), T(95569), T(94479), only('A', [T(96833)]),
    A(93759), A(93747), A(96796, carry=True),
    D(93759, i=0, at=(72.5, 77.5), text="Collect 2 Hyjal Venison Cuts from the Hyjal Stags",
      tip="The stags are all along the south road. If the cuts are slow to drop, keep riding and kill stags as you go."),
    D(93759, i=1),
    D(93747, at=(66.3, 79.0), text="Plant the Enchanted Seeds by the Ruined Ballista", obj="Ballista"),
    D(93747, at=(66.2, 83.3), text="Plant the Enchanted Seeds by the Ruined Flying Machine", obj="Flying Machine"),
    D(93747, at=(62.8, 82.8), text="Plant the Enchanted Seeds by the Ruined Catapult", obj="Catapult"),
    T(93759), T(93747),
    A(95611),
    D(95611, at=KETH, text="Bury the remains at Ketharas' shrine, beside his cave"),
    T(95611),
    A(90487),

    # ===== 2. the ancients' outpost (first flight path) ====================
    FP(260626),
    T(90487),
    A(91754), A(91755),
    D(91754, at=(56.5, 86.0), text="Collect 6 Untainted Soil"),
    D(91755, at=(57.5, 77.0), text="Collect 12 Verdant Leaves from Tainted Shrubbery",
      tip="Two elites are about in this field: Celastrus the Bitter (57) patrols it and Sunderbark (56) has been seen in it. "
          "Give both room."),
    T(91754), T(91755),
    A(91770),
    D(91770, text="Use the poultice on Fraxinus"),
    T(91770),
    A(92959, elite=True),
    D(92959, at=(63.2, 74.1), text="Strike the Corrupted Tree by the corrupted pool to call Sunderbark, kill him, "
                                   "then plant the seed in his remains",
      tip="He comes when the tree is struck, so you choose the moment. Players report he can be stunned and feared."),
    T(92959),
    A(91923, elite=True),
    D(91923, tip="A level 57 elite that patrols the shrub field east of the outpost: look for it, it has no fixed spot. "
                 "Players report it calls three or four small adds during the fight."),
    T(91923),
    A(95766), T(95766),

    # ===== 3. the Curious Crow and Felblood Scar ===========================
    A(95320), A(95317),
    T(95320), A(95318),
    D(95317), D(95318),
    T(95318), A(95319),
    D(95319, i=0, at=(43.5, 74.5)),
    A(96321),
    D(95319, i=0, at=(41.0, 81.0)),
    D(95319, i=1),
    T(95317), T(96321),
    A(96131, carry=True), A(95380), A(96262),
    D(96262, at=(48.5, 85.5), tip="There are only a dozen pinecones, around the Crow and west towards the slime pools."),
    T(95319),
    A(95378), A(95379),
    D(95379), D(95378),
    T(95379), T(95378),
    A(96435), T(96435),
    A(96255, elite=True), D(96255), T(96255),
    A(96322), T(96322),
    T(96262),

    # ===== 4. back to Ketharas, and the Moonglade trip =====================
    D(95380, tip="The slimes are back east, in the foothills north-west of the hermit's cave: on the way to Ketharas."),
    T(96131, at=KETH),
    A(92612),
    T(92612, zone=MG, tip="Fly from Bluebell at the ancients' outpost. Dendrite Starblaze is upstairs in his building in Nighthaven."),
    A(96209, zone=MG), T(96209, zone=MG),
    A(95006, zone=MG), T(95006, zone=MG),
    A(93773, zone=MG),
    T(93773, at=KETH),
    A(96930), A(92171, carry=True),
    T(96930),
    A(96931, carry=True),
    T(95380),
    A(95316),
    D(95316, at=(49.3, 69.5), text="Use the pinecones on the Ashen Reign workstations"),
    T(95316),
    only('A', [A(91881, carry=True)]),
    only('H', [A(94782, carry=True)]),

    # ===== 5. the furbolgs of Barkskin Burrow ==============================
    only('A', [
        A(92702), D(92702), T(92702),
        A(92064), D(92064, text="Break the tree branch to free Fenwick"), T(92064),
        A(96559), T(96559),
        A(93383), D(93383, at=(25.46, 74.62), text="Wait by the Personal Survival Pack until it can be opened safely"), T(93383),
    ]),
    A(93952, tip="The Barkskin furbolgs are hostile to you until this quest is done. Brerufa stands outside, at the Deadwood camp."),
    D(93952, at=(30.0, 72.5),
      tip="The Deadwood camp is a strip running east from Brerufa along the south edge, as far as 38, 67. The furbolgs here "
          "also drop Deadwood Tribal Beads: keep them."),
    T(93952),
    A(92111), A(93925, carry=True, tip="Wants 8 Deadwood Tribal Beads, which the Deadwood furbolgs drop."),
    T(92111),
    A(93831), D(93831), T(93831),
    A(91697),
    D(91697, at=(21.7, 79.2), text="Speak with Elder Pinespeaker and Elder Mistpaw at the campfire inside the burrow"),
    T(91697),
    # Deal Dread to Deadwood and Barkbound Blessings are what Meet the Elders
    # opens (see the notes at the top). The rest of the burrow opens with
    # standing, and nobody has published which standing: they are asked for
    # once, here, and the addon sets aside whatever a furbolg does not offer
    # the moment his window opens. The order of these pick-ups is kept as it
    # was first published, because a player's skips go by step number.
    A(93826),
    A(93832, text="Ask Elder Mistpaw for Shatter the Stonewatchers",
      tip="The burrow gives most of its quests as your Barkskin standing rises. If a furbolg has nothing for you, the "
          "guide drops that pick-up and moves on."),
    A(95107, text="Ask Elder Mistpaw for Deeproar Down"),
    A(94504, carry=True, text="Ask Elder Mistpaw for Barkskin Beginnings"),
    A(95108, text="Ask Elder Pinespeaker for Mystic Mix"),
    A(93833, carry=True, text="Ask Elder Pinespeaker for Wicked Wisdom"),
    A(93828, text="See whether Fennar Mossmane has work for you yet"),
    A(93830, text="Ask Fennar Mossmane for Water of Hyjal"),
    A(93834, carry=True, text="See whether Dala Fairmaw has work for you yet",
      tip="Burrow Beetles: a slow drop from the beetles in the burrow. Kill the ones in your way; it is not worth farming."),
    A(93825),
    D(93828, at=(21.0, 78.6), text="Collect 10 Dried Hanging Herbs around the burrow"),
    D(93834, opt=True),
    D(93825),
    D(93826, tip="Keep the Deadwood Tribal Beads these furbolgs drop. Brerufa takes 8 at a time for reputation, whenever "
                 "you pass her."),
    D(93833, opt=True, text="Collect Intact Owl Bodies from the Hyjal Owls around the Deadwood camp"),
    T(93828), T(93825), T(93826),
    T(93834, nodo=True), T(93833, nodo=True),

    # ===== 6. north: Elderwild, the Cradle, Mourning's Rest ================
    A(90865),
    A(92100, text="Find the Veteran of the Third War, a ghost who walks the ridge north-east of Eluneth",
      tip="He patrols and has no fixed spot: the arrow marks one point he passes. Ride the line he walks, from about "
          "19, 61 past 21, 60 and 22, 56 to 26, 53, until you meet him."),
    only('A', [
        T(91881), T(91882, carried=True),
        A(92449), A(92591), A(96674), A(95027),
        D(96674, text="Capture 6 Escaped Sheep"),
    ]),
    only('H', [
        T(94782), T(96830),
        A(95026), A(92592), A(92609),
    ]),
    T(92100), A(96550),
    D(96550, at=(8.79, 46.47), text="Use the Embroidered Scabbard and hear the veteran out"),
    T(96550, tip="He offers two more quests here. Both end on other continents: leave them."),
    only('A', [T(96674)]),
    # East to the old bridge first (the Wild Gods' quests share Mourning's
    # Rest with the camp's), taking what lies on the way: Galvinquam's gourd
    # is filled at the waterfall by the bridge, not beside him, and two of
    # Shalla'kal's three kittens are near the bridge.
    A(96979),
    A(93615, tip="Three kittens to find: Solstice near the old bridge, Brie north of it by Johun's camp, Whisperfur at "
                 "the west edge of the Deadwood chieftain's camp. The guide takes you past each."),
    D(93615, at=(38.5, 47.3), obj="Solstice", text="Find the kitten Solstice"),
    T(96931, tip="Touch the Crow Effigy on the bridge and Jereman appears."),
    A(96939), A(96978), A(96964, carry=True),
    D(96979, at=(41.5, 45.0), text="Fill Galvinquam's gourd at the waterfall by the old bridge"),
    only('A', [
        A(92015), D(92015, at=(43.91, 37.81), text="Drive the skunks away from Johun's equipment without killing them"), T(92015),
        A(92014),
    ]),
    D(93615, at=(41.9, 35.8), obj="Brie", text="Find the kitten Brie",
      tip="Seen between 41, 36 and 42.7, 34.5: a short way north-west of Johun's camp."),
    only('A', [
        D(92014, at=(40.5, 49.0), text="Collect 9 Rustleaf Fox Tails"), T(92014),
        A(96992),
    ]),
    A(96145, carry=True),
    T(96979),
    A(96991, carry=True),
    # the stags and Johun's nails and brackets are in the same burned buildings: one trip
    T(96978), A(93617), D(93617),
    only('A', [D(96992)]),
    T(93617),
    T(96939), A(96957), A(92317, carry=True),
    only('A', [A(90702)]),
    only('A', [D(92449), D(90702),
               D(92591, tip="Use the Survivor's Torch on a bone pile in the ruins; a Scourge Reanimator (level 60) comes for it.")]),
    only('H', [D(95026),
               D(92592, tip="Use the Survivor's Torch on a bone pile in the ruins; a Scourge Reanimator (level 60) comes for it.")]),
    D(96957), D(92317),
    D(90865), D(93832),
    T(96957),
    # the chieftain's camp (the "Deadwood Den" of the quest texts)
    D(95107, at=(27.6, 60.4), text="Kill Chieftain Deeproar and take his Broken Staff"),
    D(95108, at=(28.5, 57.5), text="Kill 2 Deadwood Death Mystics and destroy 2 Deadwood Cauldrons"),
    D(93830, at=(30.5, 60.5), text="Fill the waterskin at the pond outside the Deadwood den",
      tip="The data has no exact spot for the pond: look for water by the way in to the chieftain's camp."),
    D(93615, at=(26.8, 61.9), obj="Whisperfur", text="Find the kitten Whisperfur",
      tip="At the west edge of the Deadwood chieftain's camp. Chieftain Deeproar (58) is close by."),
    A(91698), D(91698), T(91698),
    A(91696), D(91696, at=(31.5, 58.62), text="Escort the Barkskin Matriarch out of the den",
               tip="An escort. Clear the camp around the cage before you open it."),
    T(93615),
    only('A', [
        T(92449), T(92591), T(90702),
        A(90750), T(90750), A(95218), T(95218), A(94832),
        T(94832, tip="Daythor's next quest takes the ring to Elwynn Forest. Leave it."),
        A(91688, carry=True),
    ]),
    only('H', [T(95026), T(92592), A(95248, carry=True)]),
    T(90865),
    # back south to the burrow with everything, the owl nests on the way
    only('A', [D(95027, at=(31.5, 78.5), text="Collect 9 Hyjal Owl Feathers from the owl nests in the valley")]),
    only('H', [D(92609, at=(31.5, 78.5), text="Collect 9 Hyjal Owl Feathers from the owl nests in the valley")]),
    T(91696),
    T(93925, nodo=True),
    T(93832), T(95107), T(95108), T(93830),
    T(94504, nodo=True),
    only('A', [T(95027)]),
    only('H', [T(92609)]),

    # ===== 7. the Shrine of Aviana and Kaylaena's workshop =================
    only('A', [T(96992), A(92593)]),
    A(96296), D(96296, at=(48.54, 56.32), text="Remove 6 Corrupted Knots from the trees around here"),
    T(96145), T(92171),
    A(92500, carry=True), A(91883), A(92147), A(96252),
    D(92147), D(96252), D(91883), D(92500),
    T(92147), T(96252), T(91883), T(96296),
    T(96796),
    A(92594), D(92594, at=(61.5, 67.0)), T(92594),
    A(92008, carry=True, tip="Ghansurok, an elite chimaera, circles the ridge by the workshop. Nami is in Everlook: this is for the trip at the end."),

    # ===== 8. Dae'gun ======================================================
    A(92960), A(95793), A(96959),
    D(96959, at=(50.5, 34.5), text="Light the two bonfires in Dae'gun",
      tip="The data has no positions for the bonfires. They are in the ruins near Yashiro."),
    only('A', [D(92593, text="Scout Dae'gun from the Horde tower")]),
    D(95793), D(92960),
    T(96964),
    A(96971), A(92335, carry=True),
    D(96971), D(92335),
    T(92960), T(95793), T(96959),
    only('A', [T(92593, tip="Johun's next quest ends back here after a ride to the far side of the Summit. Leave it.")]),
    A(96003, elite=True, tip="Use the Eye of Endless Influence on each of the two demons before you fight it."),
    D(96003, i=1), D(96003, i=0), T(96003), A(96025, carry=True),
    A(96983, elite=True), D(96983), T(96983),
    T(91877, carried=True),
    A(97009), D(97009, at=(61.0, 29.5)), T(97009),
    T(96971),

    # ===== 9. the Summit of Eternity =======================================
    only('A', [T(91688)]), only('H', [T(95248)]),
    T(96991), T(96025), T(92020, carried=True),
    FP(41861), HOME(243815),
    A(93197, carry=True),
    A(93584), A(93407), A(92533),
    D(93584), D(92533), D(93407),
    A(93521),
    T(93584), A(96303),
    T(93407), A(93127), A(93547),
    T(92533), T(93521),
    D(93547, at=(69.5, 50.5), text="Plant thorn seeds by the inn, the storage tower and the group of trees in the druid camp"),
    T(93547),
    D(96303, at=(73.5, 37.5), text="Use the Enchanted Branch to release 5 wisps around Nordrassil"),
    D(93127, at=(73.0, 34.0), text="Reactivate the sentinel stones north, west and south of the Blackthorne cultists",
      tip="The data has no positions for the three stones: they stand around the edge of the cultists' ground."),
    T(96303), T(93127),
    A(93422, elite=True), D(93422), T(93422),

    # ===== 10. the end of the hermit's story ===============================
    T(92317, at=KETH, tip="Fly from the Summit to the Tainted Foothills, then ride east to the hermit's cave."),
    T(92335, at=KETH), T(92500, at=KETH),
    A(90647),
    T(90647),
    A(92169, elite=True),
    D(92169, at=(75.0, 34.0), text="Use the Staff of the Mountain on 10 Blackthorne Pact members, then kill them",
      tip="The staff strips their wards. Use it before each fight."),
    T(92169),
    A(92833, elite=True),
    D(92833, tip="He is under the great tree, in Nordrassil Lodge. Use the Staff of the Mountain on him first."),
    T(92833),
    A(93848), T(93848, at=KETH),

    # ===== 11. the Everlook errand: mail and Kaylaena's parts ==============
    T(93197, zone=WS, tip="Fly: Summit to Tainted Foothills to Everlook."),
    A(93406, zone=WS),
    D(93406, zone=WS, at=(65.5, 41.0), text="Collect 4 Missing Mail from the Ice Thistle yetis east of Everlook"),
    T(93406, zone=WS),
    A(93269, zone=WS, carry=True),
    T(92008, zone=WS, at=(61.3, 36.9), who="Nami"),
    A(92009, zone=WS, at=(61.3, 36.9), who="Nami",
      tip="The crate goes off if it is bumped: ride gently once you are back in Hyjal. Flying with it is safe."),
    D(92009, text="Carry the crate to Kaylaena's workshop"), T(92009, tip="Kaylaena's next quest sends you scavenging in Dae'gun. Leave it unless you want it."),
    T(93269),
]

CHAPTERS = [dict(
    key={'Alliance': 'G-A-616-55~27', 'Horde': 'G-H-616-56~27'},
    replaces={'Alliance': ['G-A-616-55'], 'Horde': ['G-H-616-56']},
    zone=HY, title="Mount Hyjal: level 56.5 to 59.5", levels=(54, 60), span=(56.5, 59.5),
    plan=PLAN,
)]
