#!/usr/bin/env python3
"""Turn the character snapshot in a saved Wayfarer.lua into the environment
heretest.js replays: exactly the quests finished, held and ready, the steps
skipped by hand, the level, the zone and the spot.

    eval "$(python3 -I snapenv.py /path/to/SavedVariables/Wayfarer.lua Blak)"
"""
import json, re, sys
path, who = sys.argv[1], sys.argv[2]
s = open(path, encoding='utf-8', errors='replace').read()
i = s.index('["snapshots"]')
j = s.index('["%s-' % who, i)
blk = s[j:]
def field(k):
    m = re.search(r'\["%s"\] = "([^"]*)"' % k, blk)
    return m.group(1) if m else ''
done = re.findall(r'\d+', field('done'))
k = blk.index('["log"] = {'); e = blk.index('\n},', k)
log, ready = [], []
for l in re.findall(r'^"([^"\n]*)",?$', blk[k:e], re.M):
    p = l.split('|')
    if p[0] == 'Q':
        log.append(p[1])
        if p[4] == 'READY': ready.append(p[1])
where = field('where').split('|')
lvl = re.search(r'level (\d+)', field('who')).group(1)
c = s.index('["chars"]'); b = s.index('["%s-' % who, c)
end = s.index('\n},\n', b)
manual = re.findall(r'\["([^"\]]+:[^"\]]+)"\] = true', s[b:end])
zones = json.load(open('/home/claude/data/forever.json'))['zones'] if False else None
print('export DONEQ="%s"' % ' '.join(done))
print('export LOGQ="%s"' % ' '.join(log))
print('export READYQ="%s"' % ' '.join(ready))
print('export MANUAL="%s"' % ','.join(manual))
print('export SNAP_LEVEL=%s SNAP_ZONE="%s" POS="%s,%s" LOGCAP=40 OBJS=1' % (lvl, where[0], where[1], where[2]))
