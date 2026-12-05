#!/usr/bin/env python3
"""Everything the dataset says about a quest, on a few lines. Usage: qinfo.py id [id ...]"""
import json, sys, re, glob, collections
D = json.load(open('/home/claude/data/forever.json'))
Q, N, O, I, Z = D['quests'], D['npcs'], D['objects'], D['items'], D['zones']
XP = {}
for f in glob.glob('/home/claude/data/questiedb/support/Forever/QuestXP/xpDB-*.lua'):
    for a, l, x in re.findall(r'\[(\d+)\]\s*=\s*\{\s*(\d+)\s*,\s*(\d+)', open(f).read()): XP[a] = (int(l), int(x))

def ints(v, out=None):
    out = [] if out is None else out
    if isinstance(v, bool): return out
    if isinstance(v, int): out.append(v)
    elif isinstance(v, list):
        for e in v: ints(e, out)
    return out

def slot(v, i):
    return v[i] if isinstance(v, list) and len(v) > i else None

def zn(z): return Z.get(str(z), str(z))

def sp(rec, limit=3):
    s = (rec or {}).get('spawns') or {}
    out = []
    for z, pts in s.items():
        pts = pts or []
        if not pts: out.append('%s: no points' % zn(z)); continue
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        out.append('%s x%d centre %.1f,%.1f first %.1f,%.1f' % (zn(z), len(pts), sum(xs)/len(xs), sum(ys)/len(ys), pts[0][0], pts[0][1]))
    return '; '.join(out) or 'NO SPAWNS'

def npc(i):
    n = N.get(str(i))
    if not n: return 'npc %s ?' % i
    return 'npc %s "%s" L%s-%s rank=%s fr=%s [%s]' % (i, n.get('name'), n.get('minLevel'), n.get('maxLevel'), n.get('rank'), n.get('friendlyToFaction'), sp(n))

def obj(i):
    o = O.get(str(i))
    if not o: return 'obj %s ?' % i
    return 'obj %s "%s" [%s]' % (i, o.get('name'), sp(o))

def item(i, deep=True):
    it = I.get(str(i))
    if not it: return 'item %s ?' % i
    s = 'item %s "%s"' % (i, it.get('name'))
    if not deep: return s
    nd, od = ints(it.get('npcDrops')), ints(it.get('objectDrops'))
    extra = []
    if it.get('vendors'): extra.append('vendors %s' % ints(it.get('vendors'))[:4])
    if nd: extra.append('drops from %d npcs: ' % len(nd) + ' | '.join(npc(n) for n in nd[:4]))
    if od: extra.append('in %d objects: ' % len(od) + ' | '.join(obj(o) for o in od[:4]))
    return s + (' {' + ' ;; '.join(extra) + '}' if extra else ' {no source in data}')

def show(k):
    q = Q.get(str(k))
    if not q: print(k, 'NOT IN DATA'); return
    print('=== %s "%s" L%s req%s xp=%s races=%s flags=%s special=%s sort=%s(%s)' % (k, q.get('name'), q.get('questLevel'), q.get('requiredLevel'), XP.get(str(k)), q.get('requiredRaces'), q.get('questFlags'), q.get('specialFlags'), q.get('zoneOrSort'), zn(q.get('zoneOrSort'))))
    for key in ('preQuestSingle', 'preQuestGroup', 'nextQuestInChain', 'exclusiveTo', 'breadcrumbForQuestId', 'breadcrumbs', 'requiredMinRep', 'requiredMaxRep', 'requiredSkill', 'requiredClasses', 'sourceItemId', 'requiredSourceItems', 'parentQuest', 'childQuests', 'inGroupWith', 'reputationReward', 'extraObjectives', 'triggerEnd'):
        if q.get(key): print('   %s: %s' % (key, json.dumps(q.get(key))[:300]))
    print('   text:', ' / '.join(t for t in (q.get('objectivesText') or []) if isinstance(t, str))[:400])
    sb, fb = q.get('startedBy'), q.get('finishedBy')
    for i in ints(slot(sb, 0)): print('   START', npc(i))
    for i in ints(slot(sb, 1)): print('   START', obj(i))
    for i in ints(slot(sb, 2)): print('   START', item(i))
    for i in ints(slot(fb, 0)): print('   END  ', npc(i))
    for i in ints(slot(fb, 1)): print('   END  ', obj(i))
    ob = q.get('objectives')
    for e in (slot(ob, 0) or []): print('   OBJ kill/talk', npc(ints(e)[0]) if ints(e) else e, e[1] if isinstance(e, list) and len(e) > 1 else '')
    for e in (slot(ob, 1) or []): print('   OBJ object', obj(ints(e)[0]) if ints(e) else e, e[1] if isinstance(e, list) and len(e) > 1 else '')
    for e in (slot(ob, 2) or []): print('   OBJ item', item(ints(e)[0]) if ints(e) else e)
    for j in (3, 4, 5):
        if slot(ob, j): print('   OBJ slot%d' % j, json.dumps(slot(ob, j))[:300])
        if j == 4:
            for e in (slot(ob, 4) or []):
                for i in ints(e[0] if isinstance(e, list) else e)[:3]: print('      credit', npc(i))

if __name__ == '__main__':
    for k in sys.argv[1:]: show(k)
