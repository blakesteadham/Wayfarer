#!/usr/bin/env python3
"""Hand-planned chapters.

The generator (route.py) orders a zone by where things stand on the map. That
is good enough for most zones and wrong for some: it cannot see a road, an
elite, a flight path the data labels oddly, or which hub the zone means you
to reach first. A plan here is an ordered list of steps written by a person
who has checked the zone against public sources. This script

  * fills in positions and wording from the dataset (same as the generator),
  * plays the plan through and refuses it if a quest is picked up before
    what it depends on, worked on without being held, or never handed in,
  * writes the chapter in the generator's Lua format, in place of the
    generated chapter in Guides/Gen_<Side>.lua.

    python3 handplan.py plans/hyjal.py [--write ADDON_DIR]

Without --write it only checks the plan and prints the totals.
"""
import collections, glob, importlib.util, json, math, os, re, sys

DATA = os.environ.get('WF_DATA', '/home/claude/data/forever.json')
XPDIR = os.environ.get('WF_XP', '/home/claude/data/questiedb/support/Forever/QuestXP')
DB = json.load(open(DATA))
Q, N, O, I = DB['quests'], DB['npcs'], DB['objects'], DB['items']
XP = {}
for f in glob.glob(XPDIR + '/xpDB-*.lua'):
    for a, l, x in re.findall(r'\[(\d+)\]\s*=\s*\{\s*(\d+)\s*,\s*(\d+)', open(f).read()):
        XP[int(a)] = int(x)

ZNAME = {616: 'Mount Hyjal', 618: 'Winterspring', 493: 'Moonglade', 361: 'Felwood', 16: 'Azshara',
         331: 'Ashenvale', 148: 'Darkshore', 1657: 'Darnassus', 1519: 'Stormwind City', 12: 'Elwynn Forest',
         400: 'Thousand Needles', 44: 'Redridge Mountains', 139: 'Eastern Plaguelands', 28: 'Western Plaguelands',
         440: 'Tanaris', 490: "Un'Goro Crater", 46: 'Burning Steppes', 1638: 'Thunder Bluff', 1637: 'Orgrimmar'}
ALLI = 1 + 4 + 8 + 64 + 2 ** 32
HORDE = 2 + 16 + 32 + 128 + 2 ** 33


def ints(v, out=None):
    out = [] if out is None else out
    if isinstance(v, bool): return out
    if isinstance(v, int): out.append(v)
    elif isinstance(v, list):
        for e in v: ints(e, out)
    return out


def slot(v, i):
    return v[i] if isinstance(v, list) and len(v) > i else None


def spawns(rec):
    out = {}
    for z, pts in ((rec or {}).get('spawns') or {}).items():
        if not str(z).lstrip('-').isdigit(): continue
        good = [p for p in (pts or []) if isinstance(p, list) and len(p) >= 2 and p[0] >= 0]
        if good: out[int(z)] = good
    return out


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def dense(pts, r=5.0):
    """The middle of the busiest patch of a spawn list."""
    best, score = pts[0], -1
    for p in pts:
        near = [q for q in pts if dist(p, q) <= r]
        if len(near) > score:
            score = len(near)
            best = (sum(q[0] for q in near) / len(near), sum(q[1] for q in near) / len(near))
    return (round(best[0], 2), round(best[1], 2))


def quest(q):
    rec = Q.get(str(q))
    if not rec: raise SystemExit('quest %s is not in the dataset' % q)
    return rec


def side_of(q):
    r = quest(q).get('requiredRaces') or 0
    if not r: return 'AH'
    return ('A' if r & ALLI else '') + ('H' if r & HORDE else '')


def people(v):
    """startedBy / finishedBy -> [(kind, id, name, {zone: [points]})]"""
    out = []
    for i in ints(slot(v, 0)):
        if str(i) in N: out.append(('npc', i, N[str(i)].get('name'), spawns(N[str(i)])))
    for i in ints(slot(v, 1)):
        if str(i) in O: out.append(('obj', i, O[str(i)].get('name'), spawns(O[str(i)])))
    return out


def targets(q):
    """What a quest asks for, as the generator reads it:
    [(text, objective text, {zone: (x, y)}, elite)]"""
    rec, out = quest(q), []
    obj = rec.get('objectives')

    def named(e):
        return e[1] if isinstance(e, list) and len(e) > 1 and isinstance(e[1], str) else None
    for e in (slot(obj, 0) or []):
        ids = ints(e[0] if isinstance(e, list) else e)[:1]
        if not ids or str(ids[0]) not in N: continue
        n = N[str(ids[0])]
        where = {z: dense(p) for z, p in spawns(n).items()}
        friendly = isinstance(n.get('friendlyToFaction'), str) and n.get('friendlyToFaction')
        out.append((('Talk to ' if friendly else 'Kill ') + str(n.get('name')), named(e) or n.get('name'), where,
                    (n.get('rank') or 0) in (1, 2, 3) and not friendly))
    for e in (slot(obj, 1) or []):
        ids = ints(e[0] if isinstance(e, list) else e)[:1]
        if not ids or str(ids[0]) not in O: continue
        o = O[str(ids[0])]
        out.append(('Find ' + str(o.get('name')), named(e), {z: dense(p) for z, p in spawns(o).items()}, False))
    for e in (slot(obj, 2) or []):
        ids = ints(e[0] if isinstance(e, list) else e)[:1]
        if not ids: continue
        it = I.get(str(ids[0]))
        if not it or ids[0] == (rec.get('sourceItemId') or 0): continue
        pts, names, objnames, ranks = collections.defaultdict(list), [], [], []
        for nid in ints(it.get('npcDrops'))[:40]:
            n = N.get(str(nid))
            if not n or not spawns(n): continue
            if n.get('name') not in names: names.append(n.get('name'))
            ranks.append(n.get('rank') or 0)
            for z, p in spawns(n).items(): pts[z] += p
        for oid in ints(it.get('objectDrops'))[:40]:
            o = O.get(str(oid))
            if not o or not spawns(o): continue
            if o.get('name') not in objnames: objnames.append(o.get('name'))
            for z, p in spawns(o).items(): pts[z] += p
        src = names[:2] + objnames[:1]
        text = 'Collect ' + str(it.get('name'))
        if src: text += ' from ' + ', '.join(str(s) for s in src[:2]) + (' and others' if len(names) + len(objnames) > 2 else '')
        out.append((text, it.get('name'), {z: dense(p) for z, p in pts.items()},
                    bool(ranks) and all(r in (1, 2, 3) for r in ranks) and not objnames))
    te = rec.get('triggerEnd')
    if isinstance(te, list) and len(te) > 1 and isinstance(te[1], dict):
        where = {int(z): (p[0][0], p[0][1]) for z, p in te[1].items() if str(z).isdigit() and p and isinstance(p[0], list)}
        if where: out.append((str(te[0]), None, where, False))
    return out


# --- the plan language ------------------------------------------------------
class Step(dict):
    pass


def _step(t, q=None, **kw):
    s = Step(t=t, q=q)
    s.update({k: v for k, v in kw.items() if v is not None and v is not False})
    return s


def A(q, **kw):
    """Pick a quest up. at=(x, y), zone=, text=, tip=, side='A'|'H', elite=True"""
    return _step('accept', q, **kw)


def T(q, **kw):
    """Hand a quest in. carried=True: it may have been picked up before this chapter."""
    return _step('turnin', q, **kw)


def D(q, i=None, **kw):
    """Work on a quest. With no arguments: one step per thing the data says
    it asks for. i=n picks one of them. at=, text=, obj= write a step the
    data has nothing for. opt=True: shown under "while you're here", never
    holds the route up."""
    return _step('do', q, i=i, **kw)


def GO(zone, x, y, text, r=40, **kw):
    return _step('goto', None, zone=zone, at=(x, y), text=text, r=r, **kw)


def FP(npc, **kw):
    return _step('fp', None, npc=npc, **kw)


def HOME(npc, **kw):
    return _step('home', None, npc=npc, **kw)


def only(side, steps):
    for s in steps: s['side'] = side
    return steps


def flat(plan):
    out = []
    for s in plan:
        if isinstance(s, list): out += flat(s)
        elif isinstance(s, Step): out.append(s)
        elif s is not None: raise SystemExit('not a step: %r' % (s,))
    return out


# --- filling in from the data ----------------------------------------------
_ELITE = None


def elite_ids():
    """Quest ids the game types Elite, from the public list (see elite.py)."""
    global _ELITE
    if _ELITE is None:
        spec = importlib.util.spec_from_file_location('elite', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'elite.py'))
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        _ELITE = {i for i, v in mod.resolve()[0].items() if v[0] == 'Elite'}
    return _ELITE


def place(who, zone):
    """First starter/ender standing in the zone, else anywhere."""
    for kind, i, name, sp in who:
        if zone in sp: return kind, name, zone, sp[zone][0]
    for kind, i, name, sp in who:
        for z, pts in sp.items(): return kind, name, z, pts[0]
    return None


def resolve(plan, side, home):
    """Plan -> concrete steps for one faction: [dict(t, q, zone, x, y, text, ...)]"""
    out = []
    for s in flat(plan):
        if s.get('side') and s['side'] != side[0]: continue
        t, q = s['t'], s.get('q')
        if q is not None and side[0] not in side_of(q): continue
        zone = s.get('zone', home)
        base = dict(t=t, q=q, tip=s.get('tip'), elite=s.get('elite'), opt=s.get('opt'), minLevel=s.get('minLevel'),
                    carried=s.get('carried'), carry=s.get('carry'), entry=s.get('entry'), needq=s.get('needq'), src=s)
        if t in ('accept', 'turnin'):
            rec = quest(q)
            who = people(rec.get('startedBy') if t == 'accept' else rec.get('finishedBy'))
            got = place(who, zone)
            if s.get('at'):
                x, y = s['at']
                kind, name = (got[0], got[1]) if got else ('npc', '?')
                if 'zone' not in s and got and got[2] != home and zone == home and not any(home in sp for _, _, _, sp in who):
                    raise SystemExit('%s %s: at= given without zone=, and nobody for it stands in the home zone' % (t, q))
            elif got:
                kind, name, zone, (x, y) = got[0], got[1], got[2], got[3][:2]
            else:
                raise SystemExit('%s %s (%s): no position in the data; give at=(x, y)' % (t, q, rec.get('name')))
            name = s.get('who') or name
            if s.get('text'): text = s['text']
            elif kind == 'npc': text = 'Talk to ' + str(name)
            else:
                the = '' if "'s " in str(name) or str(name).startswith('The ') else 'the '
                text = ('Examine ' if t == 'accept' else 'Hand in at ') + the + str(name)
            out.append(dict(base, zone=zone, x=x, y=y, text=text))
        elif t == 'do':
            tg = targets(q)
            if s.get('at'):
                x, y = s['at']
                i = s.get('i')
                if i is None and len(tg) == 1 and not s.get('text'): i = 0
                out.append(dict(base, zone=zone, x=x, y=y, text=s.get('text') or (tg[i][0] if i is not None else None),
                                objText=s.get('obj') if 'obj' in s else (tg[i][1] if i is not None and len(tg) > 1 else None)))
                if out[-1]['text'] is None: raise SystemExit('do %s: at= needs text=' % q)
                continue
            idx = [s['i']] if s.get('i') is not None else list(range(len(tg)))
            if not idx: raise SystemExit('do %s (%s): the data lists nothing to do; write at= and text=' % (q, quest(q).get('name')))
            for i in idx:
                text, objtext, where, elite = tg[i]
                if zone not in where:
                    if s.get('i') is None and len(idx) > 1: continue   # a part somewhere else: wants its own step
                    raise SystemExit('do %s part %d (%s): nothing in %s; it is in %s' % (q, i, text, ZNAME.get(zone, zone), list(where)))
                x, y = where[zone]
                out.append(dict(base, zone=zone, x=x, y=y, text=s.get('text') or text,
                                objText=s.get('obj') if 'obj' in s else (objtext if len(tg) > 1 else None)))
        elif t == 'goto':
            out.append(dict(base, zone=zone, x=s['at'][0], y=s['at'][1], text=s['text'], r=s.get('r', 40)))
        elif t in ('fp', 'home'):
            n = N[str(s['npc'])]
            sp = spawns(n)
            z = zone if zone in sp else list(sp)[0]
            x, y = sp[z][0][:2]
            text = s.get('text') or (('Get the flight path from %s' if t == 'fp' else 'Set your hearthstone with %s') % n.get('name'))
            out.append(dict(base, zone=z, x=x, y=y, text=text, npc=s['npc']))
        else:
            raise SystemExit('unknown step type %r' % t)
    # A quest the game types Elite is marked whether or not the plan says so
    # (tools/qdb/elite_quests.txt): Luck Be With You went out unmarked.
    for st in out:
        if st['t'] == 'accept' and st['q'] in elite_ids() and not st.get('elite'):
            st['elite'] = True
            print('   marked elite from the public list: %d %s' % (st['q'], quest(st['q']).get('name')))
    for st in out:
        if st['zone'] != home and st['t'] != 'goto' and not st['text'].startswith('In '):
            st['text'] = 'In %s: %s%s' % (ZNAME.get(st['zone'], st['zone']), st['text'][0].lower(), st['text'][1:])
    return out


# --- playing it through -----------------------------------------------------
def check(steps, side, meta):
    """Refuse a plan a player could not follow. Returns the totals."""
    log, done, bad = {}, set(meta.get('assume_done', [])), []
    group = set()     # elite quests, and quests that only open after one
    xp = collections.Counter()
    travel, pos = 0.0, None
    seen_do = collections.defaultdict(int)
    for n, st in enumerate(steps, 1):
        t, q = st['t'], st['q']
        where = '%d %s %s' % (n, t, q if q else st['text'][:30])
        if st['zone'] == meta['zone'] and st.get('x') is not None:
            if pos: travel += dist(pos, (st['x'], st['y']))
            pos = (st['x'], st['y'])
        if t == 'accept':
            rec = quest(q)
            if q in log or q in done: bad.append('%s: already taken' % where)
            pre_any = [p for p in ints(rec.get('preQuestSingle')) if p > 0]
            pre_all = [p for p in ints(rec.get('preQuestGroup')) if p > 0]
            if pre_any and not any(p in done for p in pre_any):
                bad.append('%s (%s): needs one of %s handed in first' % (where, rec.get('name'), pre_any))
            miss = [p for p in pre_all if p not in done]
            if miss: bad.append('%s (%s): needs %s handed in first' % (where, rec.get('name'), miss))
            for e in ints(rec.get('exclusiveTo')):
                if abs(e) in done or abs(e) in log: bad.append('%s: shut out by %d' % (where, abs(e)))
            had = [p for p in pre_any if p in done]
            if st.get('elite') or (had and all(p in group for p in had)) or any(p in group for p in pre_all):
                group.add(q)
            log[q] = st
        elif t == 'do':
            if q not in log and not st.get('carried'): bad.append('%s: not holding the quest' % where)
            seen_do[q] += 1
        elif t == 'turnin':
            if q not in log and not st.get('carried'):
                bad.append('%s: not holding the quest' % where)
            if q in log:
                acc = log.pop(q)
                # anything the data says must be done here should have had a step
                need = [tg for tg in targets(q) if meta['zone'] in tg[2]]
                if need and not seen_do[q] and not acc['src'].get('nodo') and not st['src'].get('nodo'):
                    bad.append('%s (%s): handed in with no step for "%s"' % (where, quest(q).get('name'), need[0][0]))
                xp['elite' if q in group else 'plain'] += XP.get(q, 0)
                xp['quests' if q not in group else 'groupquests'] += 1
            done.add(q)
    left = [q for q, st in log.items() if not st.get('carry')]
    if left: bad.append('picked up and never handed in: %s' % ', '.join('%d %s' % (q, quest(q).get('name')) for q in left))
    return bad, xp, travel, sorted(q for q, st in log.items() if st.get('carry'))


# --- writing it -------------------------------------------------------------
def lua(s):
    return '"' + str(s).replace('\\', '\\\\').replace('"', '\\"').replace('\n', ' ') + '"'


def fmt(v):
    return ('%.2f' % v).rstrip('0').rstrip('.')


def emit(steps, side, meta, old):
    key = meta['key'][side]
    title = meta['title']
    out = ['WF:Rekey(%s, %s)' % (lua(k), lua(key)) for k in meta.get('replaces', {}).get(side, []) if k != key]
    out += ['WF:AddGuide({',
           '    key = %s, gen = true, hand = true, faction = %s, levels = { %d, %d }, cont = %s,' % (
               lua(key), lua(side), meta['levels'][0], meta['levels'][1], lua(meta.get('cont', 'K')))]
    ordv = meta.get('ord', {}).get(side) or old.get('ord')
    out.append('    ord = { EK = %s, K = %s },' % (fmt(ordv[0]), fmt(ordv[1])))
    out.append('    title = %s,' % lua(title))
    out.append('    titles = { EK = %s, K = %s },' % (lua(title), lua(title)))
    out.append('    from = %s, to = %s,' % (fmt(meta['span'][0]), fmt(meta['span'][1])))
    out.append('    steps = {')
    # objectives close together share an "area" (see route.py)
    areas, centres = {}, []
    for n, s in enumerate(steps):
        if s['t'] != 'do': continue
        for k, (z, cx, cy) in enumerate(centres):
            if z == s['zone'] and dist((cx, cy), (s['x'], s['y'])) <= 6:
                areas[n] = k; break
        else:
            centres.append((s['zone'], s['x'], s['y'])); areas[n] = len(centres) - 1
    count = collections.Counter(areas.values())
    for n, s in enumerate(steps):
        t = s['t']
        extra = []
        for k in ('tip',):
            if s.get(k): extra.append('%s = %s' % (k, lua(s[k])))
        for k in ('elite', 'opt'):
            if s.get(k): extra.append('%s = true' % k)
        if s.get('minLevel'): extra.append('minLevel = %d' % s['minLevel'])
        if s.get('needq'): extra.append('needq = %d' % s['needq'])
        if s.get('entry'):
            e = s['entry']
            extra.append('entry = { az = %d%s }' % (e['az'], ''.join(
                ', { az = %d, x = %s, y = %s }' % (z, fmt(x), fmt(y)) for z, x, y in e.get('fps', []))))
        ar = ('"a%d"' % areas[n]) if (n in areas and count[areas[n]] > 1) else None
        if t == 'goto':
            out.append('        { t = "goto", az = %d, x = %s, y = %s, r = %d, text = %s%s },' % (
                s['zone'], fmt(s['x']), fmt(s['y']), s['r'], lua(s['text']), ''.join(', ' + e for e in extra)))
        elif t in ('fp', 'home'):
            out.append('        { t = %s, %s = %d, az = %d, x = %s, y = %s, text = %s%s },' % (
                lua(t), 'fp' if t == 'fp' else 'inn', s['npc'], s['zone'], fmt(s['x']), fmt(s['y']), lua(s['text']),
                ''.join(', ' + e for e in extra)))
        elif extra:
            parts = ['t = %s' % lua(t), 'q = %d' % s['q'], 'az = %d' % s['zone'], 'x = %s' % fmt(s['x']), 'y = %s' % fmt(s['y']),
                     'text = %s' % lua(s['text'])]
            if s.get('objText'): parts.append('objText = %s' % lua(s['objText']))
            if ar: parts.append('area = %s' % ar)
            out.append('        { %s },' % ', '.join(parts + extra))
        else:
            ot = lua(s['objText']) if s.get('objText') else None
            out.append('        S(%s, %d, %d, %s, %s, %s%s),' % (
                lua(t), s['q'], s['zone'], fmt(s['x']), fmt(s['y']), lua(s['text']),
                (', %s, %s' % (ot or 'nil', ar)) if ar else ((', ' + ot) if ot else '')))
    out += ['    },', '})']
    return '\n'.join(out)


def block(src, key):
    """(start, end, text) of the WF:AddGuide block with this key, with any
    WF:Rekey lines written just above it."""
    m = re.search(r'((?:WF:Rekey\([^\n]*\)\n)*)WF:AddGuide\(\{\n    key = %s,' % re.escape(lua(key)), src)
    if not m: return None
    end = src.index('\n})', m.start()) + 3
    return m.start(), end, src[m.start():end]


def main():
    path = sys.argv[1]
    spec = importlib.util.spec_from_file_location('plan', path)
    mod = importlib.util.module_from_spec(spec)
    for name in ('A', 'T', 'D', 'GO', 'FP', 'HOME', 'only'): setattr(mod, name, globals()[name])
    spec.loader.exec_module(mod)
    write = sys.argv[sys.argv.index('--write') + 1] if '--write' in sys.argv else None
    fail = False
    for meta in mod.CHAPTERS:
        for side in ('Alliance', 'Horde'):
            if side not in meta['key']: continue
            steps = resolve(meta['plan'], side, meta['zone'])
            bad, xp, travel, carried = check(steps, side, meta)
            print('%s / %s: %d steps, %d solo quests worth %d XP; %d more quests worth %d XP need a group (elite, or only open after '
                  'an elite one); %.0f map units of riding, carried out: %s' % (
                meta['title'], side, len(steps), xp['quests'], xp['plain'], xp['groupquests'], xp['elite'], travel, carried or 'nothing'))
            for b in bad: print('   PROBLEM', b)
            if bad: fail = True; continue
            if '--list' in sys.argv:
                for n, s in enumerate(steps, 1):
                    print('   %3d %-7s %-6s %-5s %5.1f,%5.1f  %s%s' % (n, s['t'], s['q'] or '', s['zone'], s['x'], s['y'], s['text'],
                                                                   ('  [' + s['tip'] + ']') if s.get('tip') else ''))
            if write:
                f = '%s/Guides/Gen_%s.lua' % (write, side)
                src = open(f, encoding='utf-8').read()
                old = None
                for k in [meta['key'][side]] + meta.get('replaces', {}).get(side, []):
                    old = block(src, k)
                    if old: break
                if not old: raise SystemExit('no chapter %s in %s to replace' % (meta['key'][side], f))
                m = re.search(r'ord = \{ EK = ([\d.]+), K = ([\d.]+) \}', old[2])
                new = emit(steps, side, meta, dict(ord=(float(m.group(1)), float(m.group(2)))))
                open(f, 'w', encoding='utf-8').write(src[:old[0]] + new + src[old[1]:])
                print('   wrote %s into %s' % (meta['key'][side], f))
    if fail: raise SystemExit(1)


if __name__ == '__main__':
    main()
