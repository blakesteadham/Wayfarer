#!/usr/bin/env python3
"""Add plain instructions to the addon's quest data.

For every quest the guides use, append to Data/Quests.lua:

  WF.Brief[quest]    = the game's own one-paragraph statement of what to do
                       (the quest's objectives text), shown under a step
  WF.Provided[quest] = { itemID, "Item name" } for quests that hand you an
                       item to carry or use, so the addon can look in your
                       bags, say the item is there, or say it is missing

(Blake, Un'Goro: told to "collect" a wall sample that is made by using a vial,
and killing bloodpetals for a Bloodpetal that the quest gives you.)

    hints.py forever.json Data/Quests.lua Guides/*.lua
"""
import json, re, sys

db = json.load(open(sys.argv[1]))
Q, I = db['quests'], db['items']
path = sys.argv[2]
used = set()
for g in sys.argv[3:]:
    t = open(g, encoding='utf-8', errors='replace').read()
    used |= {int(x) for x in re.findall(r'S\("\w+", (\d+)', t)}
    used |= {int(x) for x in re.findall(r'\bq = (\d+)', t)}
    used |= {int(x) for x in re.findall(r'\b(?:after|handin|accept|turnin)\((\d+)', t)}

def lua(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', ' ') + '"'

brief, prov = [], []
for q in sorted(used):
    d = Q.get(str(q))
    if not d: continue
    lines = [str(x).strip() for x in (d.get('objectivesText') or []) if str(x).strip()]
    text = ' '.join(lines)
    text = re.sub(r'\$[Bb]', ' ', text)
    text = re.sub(r'\s+', ' ', text).strip()
    if text and 'no longer available' not in text.lower():
        if len(text) > 300: text = text[:297].rsplit(' ', 1)[0] + '...'
        brief.append('[%d]=%s,' % (q, lua(text)))
    src = d.get('sourceItemId')
    if isinstance(src, int) and src > 0 and str(src) in I and I[str(src)].get('name'):
        prov.append('[%d]={%d,%s},' % (q, src, lua(str(I[str(src)]['name']))))

# Quest givers that walk about. The data lists a few points along their
# path; the route can only aim at one of them. (Blake, Tanaris: Tooga was not
# at the single spot the arrow gave.) Say so, and give the stretch to search.
N = db['npcs']
wander = []
def ids(v):
    return [i for i in ((v or [None])[0] or []) if isinstance(i, int)] if v else []
for q in sorted(used):
    d = Q.get(str(q))
    if not d: continue
    for nid in ids(d.get('startedBy')):
        n = N.get(str(nid)) or {}
        for zone, pts in (n.get('spawns') or {}).items():
            if not (2 <= len(pts) <= 8): continue
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            if max(max(xs) - min(xs), max(ys) - min(ys)) < 4: continue
            a = min(pts, key=lambda p: (p[1], p[0])); b = max(pts, key=lambda p: (p[1], p[0]))
            wander.append('[%d]=%s,' % (q, lua('%s moves around. If they are not at the arrow, look between %.0f, %.0f and %.0f, %.0f.' % (n.get('name'), a[0], a[1], b[0], b[1]))))
            break
        else:
            continue
        break

s = open(path, encoding='utf-8', newline='').read()
nl = '\r\n' if '\r\n' in s else '\n'
BEGIN, END = '-- HINTS BEGIN (tools/qdb/hints.py)', '-- HINTS END'
if BEGIN in s:
    s = s[:s.index(BEGIN)].rstrip('\r\n') + nl
block = [BEGIN,
         '-- What to do, in the game\'s own words, and the items quests hand you.',
         'WF.Brief = {'] + brief + ['}', 'WF.Provided = {'] + prov + ['}', 'WF.Wander = {'] + wander + ['}', END, '']
open(path, 'w', encoding='utf-8', newline='').write(s.rstrip('\r\n') + nl + nl.join(block))
print('quests with instructions: %d, with a provided item: %d, from a giver that moves around: %d' % (len(brief), len(prov), len(wander)))
