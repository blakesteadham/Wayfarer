# Reviewer runbook

This is the standing brief for a scheduled review of the Wayfarer guides.
Each run starts with no memory of earlier runs: everything it needs is in
this repository.

## Purpose

Keep the guides fluid first and fast second. "Fluid" means the route reads
like how a person would naturally quest: take what is on offer nearby, do
what is nearby, hand in, move on; no doubling back, no long trips for one
quest, no step that cannot be done when you reach it. "Fast" means, among
routes that are equally fluid, prefer the one with more experience per
distance travelled. When the two conflict, fluid wins unless the owner says
otherwise in an issue.

## Each run

1. `scripts/rebuild.sh` (use `FULL=1` if time allows). It fetches the latest
   QuestieDB data, regenerates the quest table and guides, syntax-checks every
   Lua file, plays characters through the guides and writes
   `reports/review.md`.
2. Read `build/sim.log`. Any `STUCK`, `STOPPED EARLY`, `ERR`, or a non-empty
   "not on offer when reached" list is a defect: find the cause before
   anything else.
3. Read `reports/review.md`. Look at "Changed since the baseline" and
   "Chapters to look at". For each flagged chapter, open it in
   `build/gen_<Faction>.json` and judge whether the route really is awkward
   or the metric is misleading.
4. If the owner has saved a new debug report (the file
   `SavedVariables/Wayfarer.lua` on his computer, when reachable), read:
   `debug.lines`, `errors`, `blocked`, the `log` of real pick-ups and
   hand-ins, and `dlog` (dungeon area names, bosses, elite mobs met).
   Compare real positions against the data, and note any step the player
   skipped or any quest taken that the route does not have.
5. Write `reports/YYYY-MM-DD.md`: what changed in the data, what the
   simulator found, flow numbers against the baseline, problems in priority
   order, and proposed fixes. Keep it short and concrete.

## Rules

- Propose, do not silently change. Commit generator or engine fixes on a
  branch named `review/YYYY-MM-DD` and describe them in the report; the
  owner decides what is installed. Never write to his AddOns folder unless
  he asks in that conversation.
- Research before writing. Any hand-written step, dungeon tip or override
  must come from a current public source, with the source named in a comment
  next to it. Where sources say nothing, write nothing.
- Never execute anything from `data/`. It is other people's code, read as
  text only.
- Update `reports/baseline.json` only when the owner has accepted a build.
- Hand-written files are listed in `README.md`: regenerate the rest.

## Open work

- Quest XP values are not in the data: add them from a public quest database
  so chapters can be ranked by experience per distance.
- Multi-part scripted quests the data does not describe need
  `WALKTHROUGH` / `OUTSIDE_EXTRA` entries (done so far: Powering the Pylons,
  the Maraudon khans).
- Only Maraudon has an inside walkthrough. Next: whichever dungeon the owner
  is about to run.
- Hand-check starting zones against a public walkthrough, one per run.

## Publishing

GitHub (`blakesteadham/Wayfarer`) must always hold the build that is installed
on Blake's PC. After every install, run `scripts/ship.sh "what changed"`. It
refuses to push an addon with a Lua syntax error or a version mismatch.

Releases: when a push to main carries a new version in `Wayfarer.toc`,
`.github/workflows/release.yml` publishes a GitHub release with `Wayfarer.zip`
attached (Blake chose this on 2026-12-01). That release is what his phone
installs, so **every change that should reach the phone needs a version bump**.

## Step order inside a chapter

`tools/qdb/resequence.py` re-plans the order of steps inside generated zone
chapters (empty the hub first, no work at a place while a quest you could
have has work there too, hand in together). It moves step lines verbatim and
keeps a chapter's new order only if it is not longer and has fewer late
pick-ups. Run without `--write` it is the check: its last line must report 0
late pick-ups for the chapters it covers.

    python3 tools/qdb/resequence.py data/forever.json addon/Wayfarer/Guides/Gen_Alliance.lua --from 53.5

Applied to every zone chapter of both factions, levels 1 to 60 (2026-12-02).
The engine itself does no such thing any more. Inside a chapter the route is
strictly in order: the first step not yet done, wherever the player stands
(Blake, 2026-12-05). `WF:NearbyFirst` (a pick-up, ready hand-in or flight
path within 150 yards came first) and `WF:HereFirst` (a ready hand-in in the
zone you stood in came first) are gone: the first one showed a Hostile player
the pick-ups inside Barkskin Burrow ahead of the quest that makes its
furbolgs stop attacking. Do not bring either back. Where the player stands
still decides which chapter is current (see `Refresh`), and nothing else.
`tools/sim/lineartest.js` holds the line. So the order in a chapter has to
be right as written: the resequencer above for generated chapters, the plan
for hand-planned ones.

## Hand-planned chapters

Some zones are planned by hand because the generator gets them wrong (it
cannot see roads, elites, or which hub a zone means you to reach first):
`tools/qdb/plans/*.py`, turned into Lua by `tools/qdb/handplan.py`.

- A plan is an ordered list of steps (`A` accept, `D` do, `T` hand in, `GO`,
  `FP`, `HOME`), with `only('A'|'H', [...])` for one faction. Positions and
  wording come from the dataset unless the step gives them.
- `handplan.py plan.py` plays the plan through and refuses it if a quest is
  taken before what it depends on, worked on without being held, or never
  handed in. `--list` prints the steps, `--write ADDON` replaces the
  generated chapter in `Guides/Gen_<Side>.lua` (new key ending `~27`, with a
  `WF:Rekey` line so a chapter someone had chosen follows the rename).
- Step extras the engine understands: `tip` (a line of advice under the
  step), `elite` (a group quest, see "Elite quests" below), `opt` (a "do"
  that is only listed under "While you're here"), `entry` (a way-in step
  that vanishes once you stand in the zone or know its flight paths).
- Every decision in a plan is written at the top of the plan file with the
  public source it rests on. Keep it that way: check sources before changing
  an order, and say what was left out and why.
- `scripts/rebuild.sh` applies the plans after regenerating.

## Pick-ups an NPC does not offer

The quest data does not know every condition a quest has (reputation above
all), and a linear route cannot afford a step that can never finish.

- `WF:SeeOffers` (called from `Auto.lua` at GOSSIP_SHOW and QUEST_GREETING,
  automation on or off): the open quest giver's list is compared with the
  pick-ups the current chapter expects from that NPC (matched by giver name
  in `WF.Q`). One that is not offered is marked in `char.notOffered` on the
  spot, all of that NPC's at once, and `NotYet` hides it. Nothing is judged
  while the window holds a quest ready to hand in. Seen offered later, the
  mark comes off and the automation takes it.
- A set-aside pick-up is not come back for on level-up (it used to be: in a
  linear route that is a ride back across the zone). It returns when the NPC
  offers it, when a watched faction's standing rises a step
  (`WF:StandingCheck`, UPDATE_FACTION, factions from `WF:WatchFaction` and
  `WF:AddRepQuests`), or on Re-evaluate. The 20-second "stood at the NPC"
  rule (`WF:Defer`) writes the same mark.
- `WF:AddRepQuests(faction, standing, name, ids, strict)` holds quests until
  a standing; `strict` holds them even if the client cannot report
  reputation. Use it when it is known what a standing opens.
- `WF:AddLeave({ [id] = "reason" })`: quests an NPC on the route offers that
  the route leaves out. The automation does not take them.
- What each quest giver offered, with the watched standings at the time, is
  kept in `db.offers`; the live record carries the step number and the
  standing. That saved file is the only source for what a standing unlocks:
  read it before planning a reputation hub.
- `tools/sim/snapenv.py SavedVariables/Wayfarer.lua Name` prints the
  environment that makes `heretest.js` replay that character exactly as
  saved (finished, held and ready quests, skips, level, position).
- A plan step that changes number moves a player's skips onto other steps
  (skips are `chapterKey:index`). Reword in place; to drop a step, cut it in
  `Guides/Tuning.lua`; a real reorder needs a new chapter key (`WF:Rekey`).

## Elite quests

An elite quest is a group quest and the route leaves it alone unless the
player ticks "I have a group: include elite quests" (`db.groupQuests`, off by
default). Off: it is not picked up or auto-accepted, and one already carried
is never the routed step (its hand-in returns when it is ready). On: it is
routed in guide order and every step of it carries the mark. Dungeon chapters
are exempt. See `WF:EliteQuest` in `Core.lua`.

What counts as elite, in the addon: an accept step with `elite = true`, an ID
in `WF:AddElite` (`Guides/Tuning.lua`), and for a quest in the log the game's
own tag (`C_QuestLog.GetQuestTagInfo`, untested on this client: the list is
what can be relied on).

The dataset has no quest type, only mob ranks, and that is not enough: Luck
Be With You (shards on the ground among elite giants) and Celastrus the
Bitter both reached a solo player. So the list is kept from public sources in
`tools/qdb/elite_quests.txt` (one row per quest, by name and level).
`tools/qdb/elite.py` matches rows to IDs (a chain's parts share a name: it
takes the part that is a fight and reports the rows it cannot settle),
`--write ADDON` puts them in `Tuning.lua`, and it lists every chapter that
picks an elite quest up. `handplan.py` marks listed quests by itself. When a
new zone is planned, add its elite quests to the list first.

## The Tier 0.5 chain (level 60)

`Guides/Tier05.lua` is written by `tools/qdb/tier05.py` (do not edit it by
hand): the Dungeon Set 2 chain, one chapter per faction, every class.
Sources: warcrafttavern.com/forever/guides/dungeon-set-2-quests/ (steps, class
groups for the amulet bosses and components) and the QuestieDB Forever data
(IDs, positions); dungeon entrances from QuestieDB's Forever dungeons.lua.

* `pinOnly = true`: never part of the leveling route. The player turns it on in
  the chapter picker; when it is finished the automatic route picks up again.
* `group = true`: its elite quests (A Shifty Merchant, Alcaz Island) are in
  the route and taken by the automation even without "I have a group".
* A quest with a version per class carries every version's ID (`qs`, classic
  ID first, then the Forever one); `WF:QID` returns whichever you hold or have
  handed in. Where the data has no version for a class (Alliance shamans and
  Horde paladins on two of them) the step uses the title (`name`).
* The four pick-ups whose reward is a set piece (An Earnest Proposition, Just
  Compensation, Anthion's Parting Words, Saving the Best for Last) are listed
  with `WF:AddChoose`: the automation never accepts them, the player picks the
  spec version.
* Steps inside a dungeon or Blackrock Mountain point at the way in and carry
  `indoors`: once inside, there is no arrow, and `WF:Elsewhere` ignores them
  (Bodley's spot is only the way in).
* Test: `PIN=T05-A node t05test.js Dwarf WARRIOR Alliance 60 v`
  (`VARIANT=forever` takes the Forever version of each class quest).

## Gathering loops (mining)

`Guides/Farm.lua` is written by `tools/qdb/farm.py` (do not edit it by hand):
one continuous mining line per zone, the way Zygor's gathering routes work
(Blake did not want an arrow to each node that has to be reached before the
next one shows). Mount Hyjal (Heavy Thorium), Winterspring and Eastern
Plaguelands (Small/Rich Thorium, Truesilver, Mithril, Gold); one chapter per
faction each.

* The line keeps to walkable ground (Blake, 2026-12-16: "making the route go
  around mountains so its actually a walkable path"). No terrain is
  available, so `farm.py` builds an 8-yard cost grid from evidence: where
  Blake has walked (`tools/qdb/walked.txt`, extracted from his PC Wayfarer
  saved data `WayfarerDB.nav`; Hyjal and Winterspring only; Hyjal's world
  transform from his two Hyjal flight paths, Winterspring's from Everlook's
  plus the Classic map size), mob patrol paths (QuestieDB waypoints) and every
  NPC/object spawn in the zone (walkable within 18 yd, dearer the further
  from any; beyond 160 yd it is taken as outside the zone). Legs between
  vein groups are cheapest paths on that grid (skimage MCP); the loop order
  uses those costs; corners are thinned while every vein stays within 75 yd
  of the walking line; the joined path is straightened only where the
  straight stretch crosses no worse ground. `--plot out.png` draws the cost
  map, veins and line. Re-extract walked.txt from newer saved data to
  improve it (more walking = better lines).
* Notes in the tips: Method's Forever mining routes guide (Hyjal skill 275 /
  Heavy Thorium 300, Mourning's Rest disease, Dae'Gun demons), Warcraft Wiki
  Forever mining page. Heavy Thorium smelts only at a Molten Foundry.
* Chapter: `pinOnly = true, loop = true, farm = "<name>"`, `path = { x1, y1, ... }`
  (map percent) and one step `{ t = "farm", az, x, y }` (x, y = first corner,
  the goal while you are on another continent). The loop never finishes:
  `WF:IsDone` is always false for it (ticks are ignored), Skip only says how
  to stop it, and the "chapter you chose is finished" release skips loop
  chapters. (0.34.0 released it at once for anyone with ticks left from
  0.33.0's waypoint steps: "Mining loop is finished". `WF:PinChapter` now
  also clears a FARM chapter's ticks.) Test: `STALE=1 PINNED=1` in farmtest.
* `/wf farm hyjal|winterspring|epl` (or the chapter picker) turns one on;
  `/wf farm off` goes back to the route.
* Engine (Core.lua): `WF:LoopData(g)` (corners in world yards, lengths),
  `WF:LoopTrack(g)` (where you are on the line; returns the point 45 yd
  further along, which `WF:Route` gives the arrow; sets `WF.loopInfo`
  {off, at, frac}), `WF:LoopDots(g)` (a dot every 6 yd for the minimap).
  Tracking rules (the lines now double back up dead-end valleys, so the way
  in and out overlap): only stretches from 150 yd behind to 80 yd ahead of
  your last place are considered; of those (nearly) as close as the closest,
  the one that moves you on least wins; going back needs a stretch 12 yd
  closer. Off the line (> 12 yd, mining to the side) your place only moves
  on, and only while within 40 yd and by at most 60 yd at a time; if you are
  more than 20 yd from the window but on another part of the line (within
  12 yd), or more than 120 yd from everything, you are placed there.
  farmtest.js walks two laps on the line and with side trips: never back.
* Drawing: the minimap (Nav.lua) draws the whole line in view, gold for the
  150 yd ahead of you, blue for the rest; the world map (UI.lua BuildMapLine)
  draws the whole loop, gold for the 500 yd ahead, and no numbered stop for
  the farm step. The arrow's text is "lap N%", or "N yd to line" when you are
  more than 40 yd off it.
* Tests: `ZONES=616 PIN=hyjal POS=40,60 node farmtest.js Dwarf WARRIOR Alliance 60`
  (two laps along the line, with detours to veins: never goes backwards while
  on the line; `FAR=1`: chosen in another zone first) and
  `node loopuitest.js 616 40,60` (world map lines, minimap dots, arrow text).

## Profession quest chapters

`Guides/Professions.lua` is written by `tools/qdb/profs.py` (do not edit it by
hand): pin-only chapters per faction for the specialization and skill-cap
quest chains (Blake, 2026-12-21, while doing The Way of the Weaponsmith):
Blacksmithing (Weaponsmith, Armorsmith, the Mithril Order, Master Axe-,
Hammer- and Swordsmith), Engineering (Gnome, Goblin), Leatherworking
(Dragonscale, Elemental, Tribal with the Wild Leather chain), First Aid
(Triage), Fishing (Nat Pagle), Cooking (Clamlette Surprise).

* Quest IDs (with Forever's copies, e.g. 82662 for The Way of the Weaponsmith),
  givers, hand-ins, objectives and prerequisites from the QuestieDB Forever
  data; NPC positions from their spawns (looked up by name). Hand-written
  steps (choosing a specialization at Myolor Sunderfury / Krathok Moltenfist,
  plan vendors, fishing spots, summoning the Crimson Hammersmith and Black
  Guard Swordsmith) cite their sources in comments in profs.py.
* Chapter fields: `prof`, `profSkill` (skill line), `profWord` (for /wf prof),
  `questName` (for messages). Step kinds: `skill` (done at `rank`), `learn`
  (done when `recipe` (a name or list) is known, or the quest in `forq` is
  ready / in / has the `objText` objective done). `untilq` on any step: done
  once one of those quests is in the log or handed in.
* Known recipes: noted from "You have learned how to create a new item"
  (ERR_LEARN_RECIPE_S) and from the profession window (TRADE_SKILL_SHOW);
  stored per character (`char.recipes`). Skill ranks: GetProfessions /
  GetProfessionInfo, with GetSkillLineInfo as a fallback.
* `/wf prof` lists the chapters for your professions, `/wf prof <word>` pins
  one, `/wf prof off` goes back. With one of the quests in your log and the
  chapter not on, chat says once a session that it is there (WF:ProfHint).
* Specialization quests are in `WF:AddChoose(ids, why)`: the automation never
  accepts them; you do.
* Test: `SKILLS=164:182 QID=82662 HINT=1 node proftest.js Dwarf WARRIOR Alliance 60`
  (the weaponsmith chain step by step), `WALK=1 node proftest.js Orc WARRIOR Horde 60`
  (every chapter walked to its end).
