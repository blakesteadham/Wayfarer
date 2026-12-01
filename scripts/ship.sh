#!/usr/bin/env bash
# Publish the addon as it is installed: copy the working addon into the repo,
# check it, commit and push. Run after every install on the PC, so GitHub and
# the game never drift apart.
#
#   scripts/ship.sh "what changed, in a sentence"      (ADDON=/path/to/Wayfarer)
set -euo pipefail
cd "$(dirname "$0")/.."
ADDON="${ADDON:-/home/claude/Wayfarer}"
MSG="${1:?give a one-line description of the change}"
[ -f "$ADDON/Wayfarer.toc" ] || { echo "no addon at $ADDON"; exit 1; }
VER=$(grep -m1 '^## Version:' "$ADDON/Wayfarer.toc" | sed 's/.*: *//; s/\r$//')

# 1. every Lua file must parse
SIM="${SIM:-tools/sim}"
[ -d "$SIM/node_modules/luaparse" ] || SIM=/home/claude/tools
while IFS= read -r f; do
  node -e "require('$PWD/$SIM/node_modules/luaparse'.replace('$PWD//','/')).parse(require('fs').readFileSync(process.argv[1],'utf8'),{luaVersion:'5.1'})" "$f" \
    || { echo "syntax error in $f: not shipped"; exit 1; }
done < <(find "$ADDON" -name '*.lua')

# 2. the version in the file list and in the code must agree
grep -q "\"$VER\"" "$ADDON/Core.lua" || { echo "Core.lua does not say $VER: not shipped"; exit 1; }

# 3. copy, commit, push
rm -rf addon/Wayfarer && cp -r "$ADDON" addon/Wayfarer
cp /home/claude/tools/qdb/*.py tools/qdb/ 2>/dev/null || true
cp /home/claude/tools/*.js tools/sim/ 2>/dev/null || true
git add -A
if git diff --cached --quiet; then
  echo "nothing changed since the last push"
  if ! git rev-parse -q --verify "refs/tags/$VER" >/dev/null; then git tag "$VER" && git push -q origin "$VER" && echo "tagged $VER: release building on GitHub"; fi
  exit 0
fi
git commit -q -m "Wayfarer $VER: $MSG

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01P7vJpiBNN9e7dVyadmRKyy"
git push -q origin main
echo "pushed $VER ($(git rev-parse --short HEAD))"
# 4. a tag per version: GitHub then builds the release zip that addon
#    managers install (.github/workflows/release.yml)
if git rev-parse -q --verify "refs/tags/$VER" >/dev/null; then
  echo "tag $VER already exists: bump the version to publish a new release"
else
  git tag "$VER" && git push -q origin "$VER" && echo "tagged $VER: release building on GitHub"
fi
