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

s = open(path, encoding='utf-8', newline='').read()
nl = '\r\n' if '\r\n' in s else '\n'
BEGIN, END = '-- HINTS BEGIN (tools/qdb/hints.py)', '-- HINTS END'
if BEGIN in s:
    s = s[:s.index(BEGIN)].rstrip('\r\n') + nl
block = [BEGIN,
         '-- What to do, in the game\'s own words, and the items quests hand you.',
         'WF.Brief = {'] + brief + ['}', 'WF.Provided = {'] + prov + ['}', END, '']
open(path, 'w', encoding='utf-8', newline='').write(s.rstrip('\r\n') + nl + nl.join(block))
print('quests with instructions: %d, with a provided item: %d' % (len(brief), len(prov)))
