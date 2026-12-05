#!/usr/bin/env bash
# Rebuild everything from the public quest data and check it.
#   scripts/rebuild.sh            fetch latest data, rebuild, test, review
#   SKIP_FETCH=1 scripts/rebuild.sh   reuse data/ as it is
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
mkdir -p data build reports

# The data repositories are other people's code: they are only ever read as
# text by our own parser, never executed.
if [ -z "${SKIP_FETCH:-}" ]; then
  for pair in "questiedb https://github.com/Questie/QuestieDB.git" "questie https://github.com/Questie/Questie.git"; do
    set -- $pair
    if [ -d "data/$1/.git" ]; then git -C "data/$1" pull --ff-only --quiet; else git clone --depth 1 --quiet "$2" "data/$1"; fi
    echo "$1 at $(git -C "data/$1" log -1 --format='%h %cd')"
  done
fi

python3 -I tools/qdb/build.py data/questiedb build/forever.json | tail -3
python3 -I tools/qdb/emit.py build/forever.json addon/Wayfarer/Data/Quests.lua | tail -1
python3 -I tools/qdb/route.py build/forever.json data/questie/Database/Corrections/QuestieQuestBlacklist.lua build > build/route.log
tail -1 build/route.log
cp build/Gen_Alliance.lua build/Gen_Horde.lua addon/Wayfarer/Guides/
# Chapters planned by hand replace their generated versions (tools/qdb/plans).
for plan in tools/qdb/plans/*.py; do
  WF_DATA=build/forever.json WF_XP=data/questiedb/support/Forever/QuestXP python3 -I tools/qdb/handplan.py "$plan" --write addon/Wayfarer | grep -v "^   wrote" || true
done

# Elite (group) quests: the list the addon goes by, and a report of every
# chapter that picks one up (tools/qdb/elite_quests.txt, from public sources).
WF_DATA=build/forever.json python3 -I tools/qdb/elite.py --write addon/Wayfarer | grep -v "handled by the list\|marked in" || true

( cd tools/sim && [ -d node_modules ] || npm install --silent )
fail=0
while IFS= read -r f; do
  node -e "require('./tools/sim/node_modules/luaparse').parse(require('fs').readFileSync(process.argv[1],'utf8'),{luaVersion:'5.1'})" "$f" \
    || { echo "SYNTAX ERROR in $f"; fail=1; }
done < <(find addon/Wayfarer -name '*.lua')
[ $fail = 0 ] && echo "syntax ok"

# Play-throughs: every starting race, running every dungeon and skipping them.
rm -f build/sim-*.log
# Quick set by default (a few minutes); FULL=1 plays every starting race both
# ways, which takes much longer.
if [ -n "${FULL:-}" ]; then
  CASES=()
  for c in "Human WARRIOR Alliance" "Dwarf SHAMAN Alliance" "Gnome MAGE Alliance" "NightElf DRUID Alliance" "Skyborne MAGE Alliance" \
           "Orc HUNTER Horde" "Troll PRIEST Horde" "Tauren DRUID Horde" "Scourge WARLOCK Horde" "Skyborne ROGUE Horde"; do
    CASES+=("0 $c" "1 $c")
  done
else
  CASES=("1 Human WARRIOR Alliance" "0 NightElf DRUID Alliance" "0 Skyborne MAGE Alliance" "1 Orc HUNTER Horde" "0 Scourge WARLOCK Horde")
fi
i=0
for entry in "${CASES[@]}"; do
  run=${entry%% *}; c=${entry#* }
  [ "$run" = 0 ] && runenv="" || runenv=1
  i=$((i + 1))
  ( RUN=$runenv node tools/sim/playtest.js $c 1 2>&1 | head -1 | sed "s/^/run-dungeons=$run /" > "build/sim-$(printf %02d $i).log" ) &
  while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-2}" ]; do sleep 1; done
done
( node tools/sim/playtest.js Dwarf WARRIOR Alliance 47 2>&1 | head -1 | sed 's/^/jump-in-at-47 /' > build/sim-99.log ) &
wait
cat build/sim-*.log > build/sim.log
cat build/sim.log
if grep -q "STUCK\|STOPPED EARLY\|ERR\|not on offer when reached ([a-z]" build/sim.log; then echo "SIMULATION PROBLEMS: see build/sim.log"; fail=1; fi

python3 -I tools/review/review.py build reports
exit $fail
