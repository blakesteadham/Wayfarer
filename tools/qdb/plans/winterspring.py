# Winterspring, Alliance. Planned by hand on 2026-12-05 and checked against
# public sources (Icy Veins and Leprestore on the Winterspring shrouding potion;
# warcraft.wiki.gg / classic quest pages for the older chains).
#
# How the zone lies: you come out of Timbermaw Hold in the west (Salfa, then
# Donova Snowden at the hot springs), Starfall Village and Lake Kel'Theril are
# in the middle, Everlook is in the east with the yetis and Winterfall
# Village beyond it, and the far south (Frostwhisper and Darkwhisper Gorge)
# is elite country and the road into Mount Hyjal.
#
# Decisions:
#  * West to east on the way in, everything handed in on one pass back west.
#  * Shroud of the Winter Wilds is handed in BEFORE the trip south: its
#    potions are what make the shards and the gorge safe.
#  * Chimaera fur from the Chillwind Chimaeras by the lake (55-57), not the
#    Ravagers in the north (57-59) the generator picked.
#  * Enraged Wildkin's last part was dropped by the generator's scarce-drop
#    rule (the supplies are one fixed object). It is back.
#  * Are We There, Yeti? part 2 (two Pristine Yeti Horns) stays, with a
#    warning: it is a known slow drop (classicdb.ch comments on quest 977;
#    Blake hit it on 2026-12-05). One Skip drops the step and its hand-in.
#  * Luck Be With You (the Frostmaul Shards) is typed Elite by the game
#    (hardcorehelper.com's list of Forever elite quests): it is marked, so
#    it is only in the route for a player who has ticked "I have a group".
#    It went out unmarked on 2026-12-05 and sent a solo warrior there.
#  * Left out: Are We There, Yeti? part 3 (Tanaris and Un'Goro), The Videre
#    Elixir (Feralas), High Chief Winterfall (elite, other end of the zone),
#    Halt the Hail (elite), the mail quests (they start in Hyjal and are in
#    that chapter).
W = 618
SHROUD = ("Evie's reward is 3 Potions of Winterspring Shrouding: for 10 minutes creatures in Winterspring notice you "
          "from much closer. Keep them for the shards and for Darkwhisper Gorge.")

PLAN = [
    # --- in from Timbermaw Hold --------------------------------------------
    T(8465, carried=True),
    A(8464),
    T(980, carried=True), T(3908, carried=True),
    A(4842), A(5082),
    D(5082, i=0, at=(32.3, 36.3)),                       # Pathfinders
    D(5082, i=2, at=(40.0, 43.6)),                       # Totemics
    # --- Starfall Village and the lake -------------------------------------
    T(5249, carried=True),
    A(5244), T(5244), A(5245, carry=True), A(4861),
    D(5245),
    # --- Everlook ----------------------------------------------------------
    FP(11138), HOME(11118),
    A(6028, carry=True), A(6030, carry=True), A(5601, carry=True),
    A(3783), A(969, elite=True), A(92859),
    # --- east of town: yetis and Winterfall Village ------------------------
    D(3783, at=(65.5, 41.5), text="Collect Thick Yeti Fur from Ice Thistle Yetis"),
    D(8464, i=2, at=(66.5, 37.5)), D(8464, i=0, at=(67.0, 37.0)), D(8464, i=1, at=(66.5, 34.0),
      tip="High Chief Winterfall stands in this village. He is elite: leave him."),
    D(5082, i=1, at=(66.5, 34.0)),
    T(3783), A(977),
    D(977, at=(69.2, 40.7), text="Collect Pristine Yeti Horn from Ice Thistle Matriarchs and Patriarchs",
      tip="A slow, streaky drop. Only Matriarchs and Patriarchs carry it, in and around the yeti cave; players report "
          "the Patriarchs as the better bet. If it drags, press Skip: the hand-in steps aside with it."),
    D(92859, i=0, at=(58.0, 42.5), text="Collect Chillwind Chimaera Fur from the Chillwind Chimaeras by the lake",
      tip="The chimaeras south-west of Everlook are level 55-57. The Ravagers north of town drop it too but are 57-59."),
    D(92859, i=1, at=(58.5, 31.5), text="Collect Winterspring Owl Feather from the owls north-west of Everlook"),
    T(977, tip="Do not take Umi's next quest: it sends you to Tanaris and Un'Goro Crater."),
    T(92859, tip=SHROUD),
    # --- the south: wagon, shards, the gorge -------------------------------
    T(4861), A(4863), T(4863), A(4864),
    D(4864, i=0, at=(61.4, 60.7), text="Pick up Jaron's Supplies next to the wagon"),
    D(4864, i=1, at=(65.0, 59.0), text="Collect the Blue-feathered Amulet from the owlbeasts around the wagon",
      tip="Hailspite, a level 60 elite giant, walks the hills between Everlook and here. Give him room."),
    D(969, at=(60.5, 66.0), text="Pick the Frostmaul Shards up off the ground in Frostmaul Valley",
      tip="The valley's giants are elite, which is why the game calls this an elite quest. The shards lie on the ground: "
          "drink a Potion of Winterspring Shrouding and you need not fight the giants."),
    D(4842, tip="Only the mouth of the gorge. The demons inside are elite."),
    # --- back north and west, handing in -----------------------------------
    T(969), A(975), T(975),
    T(4864),
    T(4842), T(5082),
    T(8464),
    # --- only if the firewater chain is under way --------------------------
    D(5086, zone=361, carried=True, tip="Through Timbermaw Hold. The Toxic Horrors are in Irontree Woods, just south-west of "
                                        "the Felwood end of the tunnel."),
    T(5086, carried=True),
    A(5087),
    D(5087, at=(28.0, 34.5), text="Kill a Winterfall Runner for the Winterfall Crate",
      tip="Three runners walk the road from Timbermaw Hold to Winterfall Village. Wait by Salfa or ride the road east."),
    T(5087),
]

CHAPTERS = [dict(
    key={'Alliance': 'G-A-618-52~27'}, replaces={'Alliance': ['G-A-618-52']},
    zone=W, title="Winterspring: level 56 to 57", levels=(52, 60), span=(56, 57),
    plan=PLAN,
)]
