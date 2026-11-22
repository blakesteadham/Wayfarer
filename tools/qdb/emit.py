"""Write the compact in-addon quest table from the parsed dataset."""
import json, sys
db = json.load(open(sys.argv[1]))
Q, N, O = db['quests'], db['npcs'], db['objects']

def flat(v, out):
    if isinstance(v, list):
        for i in v: flat(i, out)
    elif isinstance(v, dict):
        for i in v.values(): flat(i, out)
    elif isinstance(v, int) and not isinstance(v, bool): out.append(v)
    return out

def split(v):
    """startedBy / finishedBy -> (npc ids, object ids). Handles merged '_add' pairs."""
    npcs, objs = [], []
    def one(part):
        if isinstance(part, list):
            if len(part) > 0 and part[0] is not None: flat(part[0], npcs)
            if len(part) > 1 and part[1] is not None: flat(part[1], objs)
        elif isinstance(part, dict):
            if part.get('1') is not None: flat(part['1'], npcs)
            if part.get('2') is not None: flat(part['2'], objs)
    def is_pair(x):
        # [old, added] produced by merging an _add correction
        return isinstance(x, list) and len(x) == 2 and all(isinstance(p, (list, dict)) or p is None for p in x) \
            and any(isinstance(p, (list, dict)) and any(isinstance(c, (list, dict)) for c in (p if isinstance(p, list) else p.values())) for p in x if p is not None) \
            and all((not isinstance(p, list)) or all(isinstance(c, (list, dict)) or c is None for c in p) for p in x if p is not None)
    one(v)
    return npcs, objs

def places(ids, table):
    out = []
    for i in ids:
        e = table.get(str(i))
        sp = e.get('spawns') if e else None
        if not isinstance(sp, dict): continue
        zones = list(sp.keys())
        pz = str(e.get('zoneID')) if e.get('zoneID') is not None else None
        if pz in sp: zones = [pz] + [z for z in zones if z != pz]
        for z in zones:
            pts = [p for p in (sp[z] or []) if isinstance(p, list) and len(p) >= 2 and isinstance(p[0], (int, float)) and p[0] >= 0]
            if pts and z.lstrip('-').isdigit() and int(z) > 0:
                out.append((int(z), pts[0][0], pts[0][1], e.get('name') or ''))
    return out

def pair(gs, es):
    """Several NPCs can start or end one quest (one per race, say). Prefer a
    giver and an ender that share a zone."""
    if gs and es:
        for g in gs:
            for e in es:
                if g[0] == e[0]: return g, e
    return (gs[0] if gs else None), (es[0] if es else None)

def place(ids, table):
    for i in ids:
        e = table.get(str(i))
        if not e: continue
        sp = e.get('spawns')
        if not isinstance(sp, dict): continue
        zones = list(sp.keys())
        pz = str(e.get('zoneID')) if e.get('zoneID') is not None else None
        if pz in sp: zones = [pz] + [z for z in zones if z != pz]
        for z in zones:
            pts = [p for p in (sp[z] or []) if isinstance(p, list) and len(p) >= 2 and isinstance(p[0], (int, float)) and p[0] >= 0]
            if pts and z.lstrip('-').isdigit() and int(z) > 0:
                return int(z), pts[0][0], pts[0][1], e.get('name') or ''
    return None

def ints(v):
    return [i for i in flat(v, []) if i > 0] if v else []

def lua_str(s):
    return '"' + str(s).replace('\\', '\\\\').replace('"', '\\"').replace('\n', ' ') + '"'

def loc(p):
    if not p: return 'nil'
    return '{%d,%s,%s,%s}' % (p[0], ('%.2f' % p[1]).rstrip('0').rstrip('.'), ('%.2f' % p[2]).rstrip('0').rstrip('.'), lua_str(p[3]))

lines, stats = [], dict(total=0, giver=0, ender=0)
for qid in sorted(Q, key=int):
    q = Q[qid]
    name = q.get('name')
    if not isinstance(name, str) or not name: continue
    sn, so = split(q.get('startedBy'))
    en, eo = split(q.get('finishedBy'))
    g, e = pair(places(sn, N) + places(so, O), places(en, N) + places(eo, O))
    lvl = q.get('questLevel') if isinstance(q.get('questLevel'), int) else 0
    req = q.get('requiredLevel') if isinstance(q.get('requiredLevel'), int) else 0
    races = q.get('requiredRaces') if isinstance(q.get('requiredRaces'), int) else 0
    classes = q.get('requiredClasses') if isinstance(q.get('requiredClasses'), int) else 0
    pre_any, pre_all = ints(q.get('preQuestSingle')), ints(q.get('preQuestGroup'))
    pre = 'nil'
    if pre_any or pre_all:
        pre = '{%s%s}' % ('{' + ','.join(map(str, pre_any)) + '}' if pre_any else 'nil',
                          ',{' + ','.join(map(str, pre_all)) + '}' if pre_all else '')
    lines.append('[%s]={%s,%d,%d,%d,%d,%s,%s,%s},' % (qid, lua_str(name), lvl, req, races, classes, loc(g), loc(e), pre))
    stats['total'] += 1; stats['giver'] += bool(g); stats['ender'] += bool(e)

head = '''-- Quest facts for every quest in WoW Forever, generated from the QuestieDB
-- Forever dataset (github.com/Questie/QuestieDB), which is offered under
-- GPLv3 terms. Do not edit by hand; it is rebuilt from that data.
--
-- [questID] = { name, questLevel, requiredLevel, raceMask, classMask,
--               giver, ender, prerequisites }
--   giver / ender = { areaID, x, y, name } on that area's map, or nil
--   prerequisites = { anyOf, allOf } quest ID lists, or nil
local _, WF = ...
WF.Q = {
'''
open(sys.argv[2], 'w', encoding='utf-8').write(head + '\n'.join(lines) + '\n}\n')
print(stats)
