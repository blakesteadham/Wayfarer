import json, re, sys, math
db = json.load(open(sys.argv[1]))
Q, N, O, Z = db['quests'], db['npcs'], db['objects'], db['zones']
zname = {'Dun Morogh': 1, 'Ironforge': 1537, 'Feralas': 357, 'Desolace': 405, 'Tanaris': 440, 'Dustwallow Marsh': 15, 'Elwynn Forest': 12}
YD = {1: (49.25, 32.83)}
def flat(x):
    out = []
    def rec(v):
        if isinstance(v, list):
            for i in v: rec(i)
        elif isinstance(v, dict):
            for i in v.values(): rec(i)
        elif isinstance(v, int): out.append(v)
    rec(x); return out
def ends(q, kind):
    v = q.get('startedBy' if kind == 'accept' else 'finishedBy')
    npcs, objs = [], []
    def take(part):
        if isinstance(part, list):
            if len(part) > 0: npcs.extend(flat(part[0]))
            if len(part) > 1: objs.extend(flat(part[1]))
        elif isinstance(part, dict):
            if '1' in part: npcs.extend(flat(part['1']))
            if '2' in part: objs.extend(flat(part['2']))
    if isinstance(v, list) and len(v) == 2 and (isinstance(v[0], (list, dict)) or v[0] is None) and isinstance(v[1], (list, dict)) and any(isinstance(x, (list, dict)) for x in (v[1] if isinstance(v[1], list) else v[1].values())) and not all(isinstance(x, int) for x in flat(v[0])[:0]):
        take(v)
    else:
        take(v)
    return npcs, objs
def spawns(ent, zone):
    sp = ent.get('spawns') or {}
    if isinstance(sp, dict):
        pts = sp.get(str(zone)) or []
        return [p for p in pts if isinstance(p, list) and len(p) >= 2 and isinstance(p[0], (int, float))]
    return []
for path in sys.argv[2:]:
    src = open(path).read()
    zm = re.search(r'local Z = "([^"]+)"', src)
    Zdef = zm.group(1) if zm else None
    print('==', path.split('/')[-1])
    for m in re.finditer(r'S\("(accept|turnin|do)",\s*(\d+|nil),\s*"((?:[^"\\]|\\.)*)",\s*"((?:[^"\\]|\\.)*)",\s*(?:[A-Z]+,\s*)?([\d.]+|nil),\s*([\d.]+|nil)(.*)', src):
        t, qid, name, text, x, y, rest = m.groups()
        if qid == 'nil': continue
        q = Q.get(qid)
        if not q:
            print('  ?? quest %s (%s) not in database' % (qid, name)); continue
        notes = []
        if q.get('name') and q['name'] != name: notes.append('name in DB: %r' % q['name'])
        if t in ('accept', 'turnin') and x != 'nil':
            x, y = float(x), float(y)
            zone = zname.get('Ironforge' if 'zone = IF' in rest else Zdef, 1)
            npcs, objs = ends(q, t)
            best = None
            for kind, ids, tab in (('npc', npcs, N), ('object', objs, O)):
                for i in ids:
                    e = tab.get(str(i))
                    if not e: continue
                    for p in spawns(e, zone):
                        sx, sy = YD.get(zone, (45.0, 30.0))
                        d = math.hypot((p[0] - x) * sx, (p[1] - y) * sy)
                        if best is None or d < best[0]: best = (d, e.get('name'), p, kind)
            if best is None:
                notes.append('no %s spawn in zone %s for %s' % ('giver' if t == 'accept' else 'ender', zone, [N.get(str(i), {}).get('name', i) for i in npcs] + ['obj %s' % O.get(str(i), {}).get('name', i) for i in objs]))
            elif best[0] > 2.5:
                notes.append('%.0f yd off: DB has %s at %.2f, %.2f (guide %.2f, %.2f)' % (best[0], best[1], best[2][0], best[2][1], x, y))
        if t == 'accept':
            rl = q.get('requiredLevel')
            gm = re.search(r'minLevel = (\d+)', rest)
            if isinstance(rl, int) and rl > 1 and (not gm or int(gm.group(1)) != rl): notes.append('required level %d (guide: %s)' % (rl, gm.group(1) if gm else 'none'))
            pre = q.get('preQuestSingle') or q.get('preQuestGroup')
        if notes: print('  %-7s %-6s %-32s %s' % (t, qid, name[:32], ' | '.join(notes)))
