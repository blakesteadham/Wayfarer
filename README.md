# Wayfarer

A standalone leveling-guide addon for World of Warcraft: Forever, plus the
tools that build and check its guides.

- `addon/Wayfarer/` is the addon. Copy that folder into
  `World of Warcraft\_forever_\Interface\AddOns\`.
- `tools/qdb/` reads the public QuestieDB Forever data and generates the quest
  table and the leveling chapters for every race, both factions.
- `tools/sim/` plays mock characters through the guides the way the addon
  would lead them, to catch dead ends before they reach the game.
- `tools/review/` scores the routes for flow (travel per quest, backtracks,
  trips to other zones) and compares against a saved baseline.
- `scripts/rebuild.sh` runs all of it: fetch data, rebuild, syntax-check,
  simulate, review.
- `AGENT.md` is the runbook for the scheduled reviewer.

## What is generated and what is written by hand

Generated, never edit by hand (rebuild instead):
`addon/Wayfarer/Data/Quests.lua`, `addon/Wayfarer/Guides/Gen_*.lua`.

Written by hand: the engine (`Core.lua`, `UI.lua`, `Auto.lua`, `Nav.lua`,
`Options.lua`, `Dungeon.lua`), dungeon walkthroughs in `Dungeons/`, the
Dwarf starting chapters and the per-character plan in `Guides/`, and the
researched overrides inside `tools/qdb/route.py` (`WALKTHROUGH`,
`OUTSIDE_EXTRA`, `DUNGEONS`).

## Rebuilding

    scripts/rebuild.sh              # fetch latest data, rebuild, quick test set
    FULL=1 scripts/rebuild.sh       # every starting race, with and without dungeons
    SKIP_FETCH=1 scripts/rebuild.sh # reuse data/ as it is

Needs Python 3, Node and git. The result is in `addon/Wayfarer/`, the test
output in `build/sim.log`, and the flow report in `reports/review.md`.

## Data and licence

Quest, NPC and object facts come from QuestieDB and Questie
(github.com/Questie), which are under the GNU GPL v3. The generated files are
derived from that data, so this repository is under GPL v3 as well: see
`LICENSE.md`. The data repositories are fetched into `data/` (not committed)
and are only ever read as text by `tools/qdb/build.py`; nothing in them is
executed.

## Known limits

- Inside instances the game gives addons no player position: dungeon
  walkthroughs are text that follows area names and boss kills.
- The simulator assumes an XP rate; the data has no quest XP values.
- About 290 older quests per faction have no Forever play-trace behind their
  giver, so a few NPCs may not be where the data says.

## Current state (0.22.2)

- `addon/Wayfarer` is the addon exactly as installed. Copy that folder into
  `World of Warcraft/_forever_/Interface/AddOns`.
- `addon/Wayfarer/Guides/Tuning.lua` holds hand tuning on top of the generated
  guides (chapter moves, cuts, extra dungeon stops, reputation gates). Its
  positions are tied to the generated files that are checked in. **Do not
  regenerate `Gen_Alliance.lua` / `Gen_Horde.lua` and ship them without
  re-checking `Tuning.lua`** (`node tools/sim/tunecheck.js addon/Wayfarer`).
- `tools/qdb/route.py` is ahead of the checked-in guides in one respect: it
  already knows about invisible "credit" markers. The checked-in guides had
  those seven lines patched by hand instead.
