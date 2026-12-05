"""Build leveling chapters for every race from the parsed quest dataset.

For each faction: zones are cut into level bands, each band becomes a chapter,
and inside a chapter the order comes from walking the zone the way a player
would: take what is on offer nearby, do what is nearby, hand in when done.
Prerequisites, required levels, race and class limits come from the data.

  python3 -I route.py forever.json blacklist.lua OUTDIR
"""
import json, sys, math, re, collections

DB = json.load(open(sys.argv[1]))
Q, N, O, I = DB['quests'], DB['npcs'], DB['objects'], DB['items']
OUT = sys.argv[3]

ALLI = 1 + 4 + 8 + 64 + 2 ** 32
HORDE = 2 + 16 + 32 + 128 + 2 ** 33
RACES = {'Human': 1, 'Orc': 2, 'Dwarf': 4, 'NightElf': 8, 'Scourge': 16, 'Tauren': 32, 'Gnome': 64, 'Troll': 128}
SKY = {'Alliance': 2 ** 32, 'Horde': 2 ** 33}
CLASS_SORTS = {-61, -81, -82, -141, -161, -162, -261, -262, -263}

# area id -> (name, continent)
ZONES = {
    12: ('Elwynn Forest', 'EK'), 40: ('Westfall', 'EK'), 44: ('Redridge Mountains', 'EK'), 10: ('Duskwood', 'EK'),
    33: ('Stranglethorn Vale', 'EK'), 1: ('Dun Morogh', 'EK'), 38: ('Loch Modan', 'EK'), 11: ('Wetlands', 'EK'),
    45: ('Arathi Highlands', 'EK'), 267: ('Hillsbrad Foothills', 'EK'), 36: ('Alterac Mountains', 'EK'),
    3: ('Badlands', 'EK'), 8: ('Swamp of Sorrows', 'EK'), 4: ('Blasted Lands', 'EK'), 51: ('Searing Gorge', 'EK'),
    46: ('Burning Steppes', 'EK'), 47: ('The Hinterlands', 'EK'), 28: ('Western Plaguelands', 'EK'),
    139: ('Eastern Plaguelands', 'EK'), 85: ('Tirisfal Glades', 'EK'), 130: ('Silverpine Forest', 'EK'),
    16591: ('Riverglades', 'EK'),
    141: ('Teldrassil', 'K'), 148: ('Darkshore', 'K'), 331: ('Ashenvale', 'K'), 406: ('Stonetalon Mountains', 'K'),
    405: ('Desolace', 'K'), 357: ('Feralas', 'K'), 440: ('Tanaris', 'K'), 490: ("Un'Goro Crater", 'K'),
    361: ('Felwood', 'K'), 618: ('Winterspring', 'K'), 16: ('Azshara', 'K'), 15: ('Dustwallow Marsh', 'K'),
    400: ('Thousand Needles', 'K'), 17: ('The Barrens', 'K'), 14: ('Durotar', 'K'), 215: ('Mulgore', 'K'),
    1377: ('Silithus', 'K'), 16651: ("Shen'dralas", 'K'), 616: ('Mount Hyjal', 'K'),
    16593: ('Zephras Isle', 'X'),
    1519: ('Stormwind City', 'EK'), 1537: ('Ironforge', 'EK'), 1657: ('Darnassus', 'K'),
    1637: ('Orgrimmar', 'K'), 1638: ('Thunder Bluff', 'K'), 1497: ('Undercity', 'EK'),
}
# Blake: Mount Hyjal should start around level 57.
START_AT = {616: 57}
SCARCE_LOG = []
SCARCE = int(__import__('os').environ.get('SCARCE', '8'))
CITIES = {1519, 1537, 1657, 1637, 1638, 1497}
# Starting zones belong to the races that begin there.
HOME = {
    12: ['Human'], 1: ['Dwarf', 'Gnome'], 141: ['NightElf'],
    14: ['Orc', 'Troll'], 215: ['Tauren'], 85: ['Scourge'], 16593: ['Skyborne'],
}
# Dungeons: name, area ids used by the data, level range, who can reach it.
# New-dungeon ranges are Blizzard's published table; the rest are the
# commonly listed Forever ranges.
DUNGEONS = [
    ('Ragefire Chasm', [2437], 13, 18, 'H'), ('The Hall of Thanes', [16919], 13, 18, 'AH'),
    ('Ruins of Lordaeron', [16611], 15, 20, 'AH'), ('Wailing Caverns', [718], 15, 24, 'AH'),
    ('The Deadmines', [1581], 17, 26, 'A'), ('Shadowfang Keep', [209], 20, 30, 'AH'),
    ('Blackfathom Deeps', [719], 24, 32, 'AH'), ('The Stockade', [717], 24, 32, 'A'),
    ('Excavation Site: Wetlands', [16732], 24, 29, 'AH'), ('City of Dalaran', [16544, 16560], 28, 33, 'AH'),
    ('Razorfen Kraul', [491, 1717], 29, 38, 'AH'), ('Gnomeregan', [721, 133], 29, 38, 'AH'),
    ('Scarlet Monastery', [796], 30, 45, 'AH'), ('Razorfen Downs', [722], 37, 46, 'AH'),
    ("Krol'dok Stronghold", [17780], 40, 45, 'AH'), ('Uldaman', [1337, 1517], 41, 51, 'AH'),
    ("Zul'Farrak", [1176, 978], 44, 54, 'AH'), ('Maraudon', [2100], 46, 55, 'AH'),
    ('Alcaz Prison', [2079], 48, 53, 'AH'), ('Sunken Temple', [1417, 1477], 50, 60, 'AH'),
    ('Blackrock Depths', [1584, 25], 52, 60, 'AH'), ('Dire Maul', [2557], 55, 60, 'AH'),
    ('Blackrock Spire', [1583], 55, 60, 'AH'), ('Stratholme', [2017], 58, 60, 'AH'),
    ('Scholomance', [2057], 58, 60, 'AH'), ("Shaper's Terrace", [16985], 58, 60, 'AH'),
]
WINDOW = int(__import__("os").environ.get("WINDOW", "3"))
DUNGEON_OF = {a: d for d in DUNGEONS for a in d[1]}
DUNGEON_AREAS = set(DUNGEON_OF) - {133, 25}


def ints(v, out=None):
    out = [] if out is None else out
    if isinstance(v, list):
        for e in v: ints(e, out)
    elif isinstance(v, dict):
        for e in v.values(): ints(e, out)
    elif isinstance(v, int) and not isinstance(v, bool):
        out.append(v)
    return out


def num(v, default=0):
    return v if isinstance(v, (int, float)) and not isinstance(v, bool) else default


def slot(v, i):
    """i-th positional part of a {npcs, objects, items} style value."""
    if isinstance(v, list): return v[i] if i < len(v) else None
    if isinstance(v, dict): return v.get(str(i + 1))
    return None


def spawns(rec, zone=None):
    """{zone: [(x, y)]} with unusable points dropped."""
    out = {}
    sp = rec.get('spawns') if rec else None
    if not isinstance(sp, dict): return out
    for z, pts in sp.items():
        if not z.lstrip('-').isdigit(): continue
        good = [(p[0], p[1]) for p in (pts or []) if isinstance(p, list) and len(p) >= 2
                and isinstance(p[0], (int, float)) and isinstance(p[1], (int, float))]
        out[int(z)] = good
    inst = {z: p for z, p in out.items() if z in DUNGEON_AREAS}
    return inst or out


def dist(a, b):
    # Zone maps are about 3:2, so a percent east-west is longer than north-south.
    return math.hypot((a[0] - b[0]) * 1.5, a[1] - b[1])


def dense(pts, r=5.0):
    """Centre of the densest clump of points."""
    pts = [p for p in pts if p[0] >= 0]
    if not pts: return None
    if len(pts) > 400: pts = pts[::len(pts) // 400 + 1]
    best, bestn = None, -1
    for p in pts:
        near = [q for q in pts if dist(p, q) <= r]
        if len(near) > bestn: best, bestn = near, len(near)
    return (sum(p[0] for p in best) / len(best), sum(p[1] for p in best) / len(best))


# --- hidden quests (Questie's blacklist, read as text) ----------------------
HIDDEN = set()
try:
    for m in re.finditer(r'^\s*\[(\d+)\]\s*=\s*([^,\n]+),', open(sys.argv[2], encoding='utf-8', errors='replace').read(), re.M):
        expr = m.group(2).strip()
        if expr == 'true' or expr == 'HIDE_ON_MAP' or expr.startswith('not Questie.IsSoD') \
                or re.search(r'(?<!not )Questie\.IsForever', expr):
            HIDDEN.add(int(m.group(1)))
except OSError:
    pass


# --- quest facts ------------------------------------------------------------
class Quest:
    pass


def item_sources(item_id):
    it = I.get(str(item_id))
    if not it: return None
    srcs = [N[str(n)] for n in ints(it.get('npcDrops')) if str(n) in N and spawns(N[str(n)])]
    objs = [O[str(o)] for o in ints(it.get('objectDrops')) if str(o) in O and spawns(O[str(o)])]
    if not srcs and not objs or len(srcs) + len(objs) > 6: return None
    pts = collections.defaultdict(list)
    for r in srcs + objs:
        for z, p in spawns(r).items(): pts[z] += p
    names = []
    for r in srcs + objs:
        if r.get('name') not in names: names.append(r.get('name'))
    rec = {'name': '%s (from %s)' % (it.get('name'), ', '.join(str(n) for n in names[:2])),
           'spawns': {str(z): [list(dense(p))] for z, p in pts.items() if dense(p)}}
    return rec


def who(v):
    out = []
    for i in ints(slot(v, 0)):
        if str(i) in N: out.append(('npc', i, N[str(i)]))
    for i in ints(slot(v, 1)):
        if str(i) in O: out.append(('obj', i, O[str(i)]))
    for i in ints(slot(v, 2)):
        rec = item_sources(i)
        if rec: out.append(('item', i, rec))
    return out


def faction_of(q):
    races = num(q.get('requiredRaces'))
    if races:
        return ('A' if races & ALLI else '') + ('H' if races & HORDE else '')
    sides = set()
    for kind, _, rec in who(q.get('startedBy')) + who(q.get('finishedBy')):
        f = rec.get('friendlyToFaction')
        if isinstance(f, str) and f: sides.add(f)
    if sides and all(s in ('A', 'H') for s in sides) and len(sides) == 1:
        return sides.pop()
    return 'AH'


def elite(npc_ids):
    ranks = [num(N[str(i)].get('rank')) for i in npc_ids if str(i) in N]
    return bool(ranks) and all(r in (1, 2, 3) for r in ranks)


def targets(q):
    """Things to do for a quest: [(text, objText, {zone: (x, y)}, elite, needs)]"""
    out = []
    obj = q.get('objectives')
    def named(entry):
        return entry[1] if isinstance(entry, list) and len(entry) > 1 and isinstance(entry[1], str) else None
    for entry in (slot(obj, 0) or []):
        ids = ints(entry[0] if isinstance(entry, list) else entry)[:1]
        if not ids or str(ids[0]) not in N: continue
        n = N[str(ids[0])]
        where = {z: dense(p) for z, p in spawns(n).items()}
        # A friendly NPC as an objective is someone to speak to, not a kill.
        verb = 'Talk to ' if isinstance(n.get('friendlyToFaction'), str) and n.get('friendlyToFaction') else 'Kill '
        # Not a creature at all: an invisible marker the game uses to credit
        # "place this here" or "go there" objectives. The spot is real; there
        # is nobody to talk to or kill. Name the quest, and tie the step to
        # the objective by its number so it ticks off when that part is done.
        if re.fullmatch(r'(kill )?credit|.*\b(kill credit|quest credit|credit bunny|bunny)\b.*', str(n.get('name') or ''), re.I):
            slot0 = slot(obj, 0) or []
            only0 = not (slot(obj, 1) or slot(obj, 2))
            k = slot0.index(entry) + 1
            out.append(('%s: do it at this spot (part %d of %d)' % (q.get('name'), k, len(slot0)),
                        ('#%d' % k) if only0 else None, where, False, ids))
            continue
        out.append((verb + str(n.get('name')), named(entry) or n.get('name'), where, elite(ids), ids))
    for entry in (slot(obj, 1) or []):
        ids = ints(entry[0] if isinstance(entry, list) else entry)[:1]
        if not ids or str(ids[0]) not in O: continue
        o = O[str(ids[0])]
        where = {z: dense(p) for z, p in spawns(o).items()}
        out.append(('Find ' + str(o.get('name')), named(entry), where, False, []))
    for entry in (slot(obj, 2) or []):
        ids = ints(entry[0] if isinstance(entry, list) else entry)[:1]
        if not ids: continue
        it = I.get(str(ids[0]))
        if not it or ids[0] == num(q.get('sourceItemId')): continue
        pts, names, npcs = collections.defaultdict(list), [], []
        for nid in ints(it.get('npcDrops'))[:40]:
            n = N.get(str(nid))
            if not n: continue
            sp = spawns(n)
            if sp:
                npcs.append(nid)
                if n.get('name') not in names: names.append(n.get('name'))
            for z, p in sp.items(): pts[z] += p
        objnames = []
        for oid in ints(it.get('objectDrops'))[:40]:
            o = O.get(str(oid))
            if not o: continue
            sp = spawns(o)
            if sp and o.get('name') not in objnames: objnames.append(o.get('name'))
            for z, p in sp.items(): pts[z] += p
        src = names[:2] + objnames[:1]
        text = 'Collect ' + str(it.get('name'))
        if src:
            text += ' from ' + ', '.join(str(s) for s in src[:2]) + (' and others' if len(names) + len(objnames) > 2 else '')
        where = {z: dense(p) for z, p in pts.items()}
        out.append((text, it.get('name'), where, elite(npcs) and not objnames, npcs))
    for entry in (slot(obj, 4) or []):
        ids = ints(entry[0] if isinstance(entry, list) else entry)
        pts = collections.defaultdict(list)
        for nid in ids:
            for z, p in spawns(N.get(str(nid))).items(): pts[z] += p
        label = entry[2] if isinstance(entry, list) and len(entry) > 2 and isinstance(entry[2], str) else None
        if pts: out.append((label or (q.get('objectivesText') or [''])[0], label, {z: dense(p) for z, p in pts.items()}, elite(ids), ids))
    te = q.get('triggerEnd')
    if isinstance(te, list) and len(te) > 1 and isinstance(te[1], dict):
        where = {}
        for z, p in te[1].items():
            if z.isdigit() and p and isinstance(p[0], list): where[int(z)] = (p[0][0], p[0][1])
        if where: out.append((str(te[0]), None, where, False, []))
    return [t for t in out if True]


QUESTS = {}
for qid, q in Q.items():
    name = q.get('name')
    ql, rl = num(q.get('questLevel')), num(q.get('requiredLevel'))
    if not isinstance(name, str) or not name or ql <= 0 or ql > 60: continue
    if int(qid) in HIDDEN: continue
    sort = q.get('zoneOrSort')
    if isinstance(sort, int) and sort < 0 and sort not in CLASS_SORTS: continue
    if isinstance(sort, str): continue
    if num(q.get('specialFlags')) & 1: continue
    if num(q.get('questFlags')) & 64: continue
    if any(q.get(k) for k in ('requiredSkill', 'requiredMinRep', 'requiredMaxRep', 'requiredMaxLevel', 'parentQuest',
                              'requiredSpell', 'requiredSpecialization', 'availableStartingWith', 'requiredRanks')):
        continue
    x = Quest()
    x.id, x.name, x.ql, x.rl = int(qid), name, ql, max(rl, 1)
    x.races, x.classes = num(q.get('requiredRaces')), num(q.get('requiredClasses'))
    x.sort = sort if isinstance(sort, int) else 0
    x.faction = faction_of(q)
    x.givers = [(kind, i, rec, spawns(rec)) for kind, i, rec in who(q.get('startedBy'))]
    x.enders = [(kind, i, rec, spawns(rec)) for kind, i, rec in who(q.get('finishedBy'))]
    # Camping-trainer quests are left out along with the rest of camping.
    if any(rec.get('subName') == 'Adventurer' for _, _, rec, _ in x.givers + x.enders): continue
    x.pre_any = [i for i in ints(q.get('preQuestSingle')) if i > 0]
    x.pre_all = [i for i in ints(q.get('preQuestGroup')) if i > 0]
    x.excl = [abs(i) for i in ints(q.get('exclusiveTo'))]
    x.crumb_for = [i for i in ints(q.get('breadcrumbForQuestId')) if i > 0]
    x.text = (q.get('objectivesText') or [''])
    x.text = x.text[0] if isinstance(x.text, list) and x.text and isinstance(x.text[0], str) else ''
    x.targets = targets(q)
    x.dungeon = DUNGEON_OF.get(x.sort)
    if not x.dungeon:
        zs = [z for t in x.targets for z in t[2]]
        if zs and all(z in DUNGEON_OF for z in zs): x.dungeon = DUNGEON_OF[zs[0]]
    x.elite = bool(x.targets) and any(t[3] for t in x.targets) and not x.dungeon
    # Quests that hang on a drop from a handful of mobs are a wait, not a
    # quest: too few to kill and no telling how rarely it drops. (Blake, Searing
    # Gorge: five Dark Iron Steamsmiths for the Smithing Tuyere.) The data has
    # no drop rates, so the number of places the droppers stand is the test.
    x.scarce = None
    if not x.dungeon:
        need = [(i, 'to start it') for i in ints((q.get('startedBy') or [None, None, None])[2] if len(q.get('startedBy') or []) > 2 else None)]
        for entry in (slot(q.get('objectives'), 2) or []):
            ids = ints(entry[0] if isinstance(entry, list) else entry)[:1]
            if ids and ids[0] != num(q.get('sourceItemId')): need.append((ids[0], 'to finish it'))
        for item, why in need:
            it = I.get(str(item))
            if not it: continue
            mobs = sum(len(p) for nid in ints(it.get('npcDrops')) if str(nid) in N for p in spawns(N[str(nid)]).values())
            objs = sum(len(p) for oid in ints(it.get('objectDrops')) if str(oid) in O for p in spawns(O[str(oid)]).values())
            if it.get('vendors') or objs >= 3 or (mobs == 0 and objs == 0): continue
            if why == 'to start it':
                # a quest that only starts once a mob drops its item: either a
                # chance drop, or one named mob that may not be up
                if mobs:
                    x.scarce = '%s has to drop from a mob before the quest even starts' % it.get('name')
                    break
                continue
            # One spawn is a named mob carrying the thing: a normal quest.
            if mobs + objs <= 1: continue
            if mobs + objs < SCARCE:
                x.scarce = '%s drops from only %d spawns' % (it.get('name'), mobs + objs)
                break
    if x.scarce: x.elite = True
    QUESTS[x.id] = x
    if x.scarce: SCARCE_LOG.append((x.id, x.name, x.scarce))


def giver_in(x, zone):
    for kind, i, rec, sp in x.givers:
        if sp.get(zone):
            p = sp[zone][0]
            if p[0] >= 0: return (p[0], p[1], rec.get('name') or '', kind)
    return None


def ender_in(x, zone):
    for kind, i, rec, sp in x.enders:
        if sp.get(zone):
            p = sp[zone][0]
            if p[0] >= 0: return (p[0], p[1], rec.get('name') or '', kind)
    return None


def ender_zones(x):
    return {z for _, _, _, sp in x.enders for z, p in sp.items() if p and p[0][0] >= 0}


def fits(x, side, race=None):
    letter = side[0]
    if letter not in x.faction: return False
    if x.races:
        mask = ALLI if side == 'Alliance' else HORDE
        if not x.races & mask: return False
    return True


def race_ok(x, races, side):
    """Can any of these races take the quest?"""
    if not x.races or not races: return True
    for r in races:
        bit = SKY[side] if r == 'Skyborne' else RACES[r]
        if x.races & bit: return True
    return False


# --- chapters ---------------------------------------------------------------
def bands(levels):
    """Cut a zone's quest levels into bands of about seven levels."""
    lv = sorted(levels)
    if not lv: return []
    out, start = [], lv[0]
    lo, hi = lv[0], lv[-1]
    # Zones whose quests spread over ten levels or more are two visits, not
    # one: otherwise you arrive able to do a handful and outgrow the rest.
    n = max(1, round((hi - lo + 1) / 6.5))
    size = math.ceil((hi - lo + 1) / n)
    return [(lo + i * size, min(hi, lo + (i + 1) * size - 1)) for i in range(n)]


def trim(levels):
    """Drop stray levels far from the body of the zone (a level 40 class quest
    handed out in a starting zone, say)."""
    lv = sorted(levels)
    if len(lv) < 6: return lv
    med = lv[len(lv) // 2]
    keep = [l for l in lv if abs(l - med) <= 14]
    # then peel thin tails
    while len(keep) > 6 and keep[-1] - keep[-2] > 4: keep.pop()
    while len(keep) > 6 and keep[1] - keep[0] > 4: keep.pop(0)
    return keep


def plan(side):
    """[(zone, lo, hi, races)] in play order for the 'home continent first' case."""
    chapters = []
    for zone, (zname, cont) in ZONES.items():
        home = HOME.get(zone)
        if home and not any((r in ('Human', 'Dwarf', 'Gnome', 'NightElf')) == (side == 'Alliance') or r == 'Skyborne' for r in home):
            continue
        qs = [x for x in QUESTS.values() if fits(x, side) and giver_in(x, zone) and not x.dungeon and not x.classes
              and (not home or race_ok(x, home, side)) and x.sort in ({zone, 0} | SUBZONES.get(zone, set()))]
        lv = trim([x.ql for x in qs])
        if len(lv) < (3 if zone in CITIES else 5): continue
        made = []
        cut = [[lo, hi, sum(1 for l in lv if lo <= l <= hi)] for lo, hi in bands(lv)]
        # A visit with only a few quests is not worth its own trip: fold it
        # into the neighbouring visit to the same zone.
        while True:
            # never into a visit more than twelve levels wide
            ok = [(cut[i][2], i, j) for i in range(len(cut)) if cut[i][2] < 9
                  for j in (i - 1, i + 1) if 0 <= j < len(cut)
                  and max(cut[i][1], cut[j][1]) - min(cut[i][0], cut[j][0]) + 1 <= 12]
            if not ok: break
            _, i, j = min(ok, key=lambda t: (t[0], -cut[t[2]][2]))
            a, b = min(i, j), max(i, j)
            cut[a:b + 1] = [[cut[a][0], cut[b][1], cut[a][2] + cut[b][2]]]
        for lo, hi, n in cut:
            if n >= 3:
                inb = sorted(l for l in lv if lo <= l <= hi)
                # "at": the level this visit really starts paying off, the
                # point a quarter of the way into its quests. A zone is placed
                # in the route by this, not by its single lowest quest.
                made.append(dict(zone=zone, lo=lo, hi=hi, cont=cont, races=home, name=zname, at=inb[len(inb) // 4]))
        for i, ch in enumerate(made):
            # pool limits: no gaps between a zone's bands
            ch['plo'] = -1 if i == 0 else ch['lo'] - 5
            ch['phi'] = ch['hi'] if i < len(made) - 1 else ch['hi'] + 3
        chapters += made
    return chapters


SUBZONES = {12: {9}, 1: {132}, 141: {188}, 14: {363}, 215: {220}, 85: {154}}
LOG = []


def simulate(ch, side, done, carried, later):
    """Order one chapter. Returns steps; updates done and carried."""
    zone, lo, hi = ch['zone'], ch['lo'], ch['hi']
    pool = {}
    for x in QUESTS.values():
        if x.id in done or x.id in carried or x.id in USED[side]: continue
        if not fits(x, side) or not race_ok(x, ch['races'], side): continue
        g = giver_in(x, zone)
        if not g: continue
        if x.elite: continue
        if x.dungeon: continue  # dungeon quests live in the dungeon stop
        if not (ch['plo'] <= x.ql <= ch['phi']) or x.rl > hi + 1: continue
        pool[x.id] = x
    steps, log, L = [], {}, float(lo)
    closing, last_trip = 0, False
    todo = {}      # quest id -> list of pending target indexes in this zone
    pos = None

    cont = ch['cont']

    def errand_zone(zs):
        """A zone off this chapter's map that is still a sensible trip: same
        continent, and not somewhere a later chapter goes anyway."""
        if any(z in later and later[z] <= hi + 4 for z in zs): return None
        for z in sorted(zs):
            if z in ZONES and z != zone and (ZONES[z][1] == cont or cont == 'X'): return z
        return None

    def reachable(x):
        """Everything the quest needs is here, in a chapter still to come, or
        a same-continent trip at the end of this one."""
        if x.dungeon: return True
        ez = ender_zones(x)
        if not ez: return False
        waits = False
        for t in x.targets:
            if not t[2] or zone in t[2]: continue
            zs = set(t[2])
            if errand_zone(zs) is not None: continue
            if any(z in later for z in zs): waits = True
            else: return False
        if zone in ez:
            return not waits or zone in later
        if errand_zone(ez) is not None: return not waits
        return any(z in later for z in ez)

    def available(x):
        if x.rl > math.floor(L) or x.ql > math.floor(L) + 3: return False
        if x.pre_any and not any(p in done for p in x.pre_any): return False
        if any(p not in done for p in x.pre_all): return False
        for e in x.excl:
            o = QUESTS.get(e)
            if (e in done or e in log or e in carried) and o and (not o.races or not x.races or o.races & x.races) \
                    and (not o.classes or not x.classes or o.classes & x.classes):
                return False
        if any(c in done or c in log or c in carried for c in x.crumb_for): return False
        return True

    def complete(qid):
        return not todo.get(qid) and not REMAIN.get(qid)

    active = dict(carried)
    for qid in list(active):
        x = QUESTS[qid]
        todo[qid] = [i for i in REMAIN.get(qid, []) if zone in x.targets[i][2]]
        REMAIN[qid] = [i for i in REMAIN.get(qid, []) if zone not in x.targets[i][2]]
    guard = 0
    while guard < 5000:
        guard += 1
        cand = []
        nlog = sum(1 for q in log if not QUESTS[q].classes) + sum(1 for q in active if todo.get(q))
        for x in pool.values():
            if x.id in log or x.id in done or x.id in DROPPED: continue
            if nlog >= 20 and not x.classes: continue
            if closing > 2: break
            if not available(x): continue
            if not reachable(x):
                DROPPED[x.id] = 'needs a zone the route does not visit afterwards'
                continue
            g = giver_in(x, zone)
            cand.append((1.0 if x.ql <= L + 1 else 1.4, 'A', x, g))
        for qid in list(log) + list(active):
            x = QUESTS[qid]
            for i in todo.get(qid, []):
                p = x.targets[i][2].get(zone)
                if p: cand.append((1.15, 'D', x, (p[0], p[1], i)))
            for i in REMAIN.get(qid, []):
                ez_ = errand_zone(set(x.targets[i][2]))
                if ez_ and x.targets[i][2].get(ez_):
                    pt = x.targets[i][2][ez_]
                    cand.append((1.0, 'E', x, (pt[0], pt[1], i, ez_)))
            if complete(qid) and not x.dungeon:
                e = ender_in(x, zone)
                if e: cand.append((0.9, 'T', x, e))
                elif errand_zone(ender_zones(x)):
                    z_ = errand_zone(ender_zones(x))
                    e = ender_in(x, z_)
                    if e: cand.append((1.0, 'F', x, e + (z_,)))
        if not cand:
            waiting = [x for x in pool.values() if x.id not in log and x.id not in done and x.id not in DROPPED and x.rl <= hi + 1]
            if waiting and L < hi + 1:
                L += 0.5
                continue
            break
        if pos is None:
            # Start where the most low-level quests are handed out.
            acc = [c for c in cand if c[1] == 'A'] or cand
            first = min(acc, key=lambda c: (c[2].rl, c[2].ql, c[2].id))
            pos = (first[3][0], first[3][1])
        def cost(c):
            if c[1] in 'EF':  # trips off the map come last, grouped by zone
                return 1000 + c[3][-1] + (0.5 if c[1] == 'F' else 0)
            return dist(pos, c[3]) * c[0] + (0.01 if c[1] == 'D' else 0)
        w, kind, x, p = min(cand, key=lambda c: (cost(c), c[2].id))
        if kind in 'EF':
            if not last_trip: closing += 1
            last_trip = True
            zn = ZONES[p[-1]][0]
            if kind == 'E':
                t = x.targets[p[2]]
                REMAIN[x.id].remove(p[2])
                steps.append(('do', x.id, p[3], p[0], p[1], 'In %s: %s' % (zn, t[0]), t[1], len(x.targets) > 1))
            else:
                steps.append(('turnin', x.id, p[4], p[0], p[1], 'In %s: talk to %s' % (zn, p[2]), None, None))
                done.add(x.id)
                log.pop(x.id, None); active.pop(x.id, None); carried.pop(x.id, None)
            continue
        last_trip = False
        pos = (p[0], p[1])
        if kind == 'A':
            log[x.id] = True
            USED[side].add(x.id)
            here = [i for i, t in enumerate(x.targets) if zone in t[2] and t[2][zone]]
            away = [i for i, t in enumerate(x.targets) if t[2] and not (zone in t[2] and t[2][zone])]
            todo[x.id], REMAIN[x.id] = here, away
            verb = {'npc': 'Talk to ', 'obj': 'Read the ', 'item': 'Get '}[p[3]]
            steps.append(('accept', x.id, zone, p[0], p[1], verb + p[2], None, None))
        elif kind == 'D':
            t = x.targets[p[2]]
            todo[x.id].remove(p[2])
            steps.append(('do', x.id, zone, p[0], p[1], t[0], t[1], len(x.targets) > 1))
        else:
            if not x.targets and x.text and not any(s[0] == 'do' and s[1] == x.id for s in steps) and False:
                pass
            steps.append(('turnin', x.id, zone, p[0], p[1], 'Talk to ' + p[2], None, None))
            done.add(x.id)
            log.pop(x.id, None); active.pop(x.id, None); carried.pop(x.id, None)
            if not x.classes and not x.races or True:
                L = min(hi + 1.0, L + 1.0 / (3.0 + x.ql / 5.0)) if not x.classes else L
    for qid in log:
        carried[qid] = True
    for x in pool.values():
        if x.id not in USED[side] and x.id not in DROPPED:
            why = []
            if x.pre_any and not any(p in done for p in x.pre_any): why.append('pre ' + ','.join(str(p) for p in x.pre_any))
            if any(p not in done for p in x.pre_all): why.append('preall ' + ','.join(str(p) for p in x.pre_all if p not in done))
            if x.rl > math.floor(L) or x.ql > math.floor(L) + 3: why.append('level L=%.1f rl=%d' % (L, x.rl))
            if not why:
                nl = sum(1 for q in log if not QUESTS[q].classes)
                if any(c in done or c in log or c in carried for c in x.crumb_for): why.append('lead-in to a quest already taken')
                elif nl >= 20: why.append('log full')
                else: why.append('alternative of a quest already taken')
            DROPPED[x.id] = 'not on offer: ' + '; '.join(why)
    return steps


# --- inns and flight paths --------------------------------------------------
FLIGHT, INNS = collections.defaultdict(list), collections.defaultdict(list)
for nid, n in N.items():
    sub, nm = str(n.get('subName') or ''), str(n.get('name') or '')
    fl = num(n.get('npcFlags'))
    side_ = n.get('friendlyToFaction') if isinstance(n.get('friendlyToFaction'), str) else ''
    is_fm = fl & 8 or any(w in sub for w in ('Gryphon Master', 'Wind Rider Master', 'Hippogryph Master', 'Bat Handler', 'Flight Master',
                                              'Flight Mistress'))
    is_inn = (fl & 128 or sub == 'Innkeeper' or nm.startswith('Innkeeper')) and not is_fm
    if not (is_fm or is_inn) or not side_: continue
    for z, pts in spawns(n).items():
        # (Moonglade, 493, has no chapter of its own but hand-planned chapters fly there)
        if (z in ZONES or (is_fm and z == 493)) and pts and pts[0][0] >= 0:
            (FLIGHT if is_fm else INNS)[z].append((int(nid), nm, side_, pts[0]))


def services(ch, side):
    """Add 'set your hearthstone' and 'get the flight path' stops where the
    route already passes closest to them."""
    steps, zone = ch['steps'], ch['zone']
    def nearest(pt):
        best, bi = 1e9, None
        for i, st in enumerate(steps):
            if st[0] in ('note', 'fp', 'home') or st[3] is None or st[2] != zone: continue
            dd = dist(pt, (st[3], st[4]))
            if dd < best: best, bi = dd, i
        return best, bi
    if not any(st[0] not in ('note',) and st[2] == zone for st in steps): return
    for nid, nm, f, pt in FLIGHT.get(zone, []):
        if side[0] not in f: continue
        dd, i = nearest(pt)
        if i is None: continue
        steps.insert(i, ('fp', nid, zone, pt[0], pt[1], 'Get the flight path from ' + nm, None, None))
    best = None
    for nid, nm, f, pt in INNS.get(zone, []):
        if side[0] not in f: continue
        close = [i for i, st in enumerate(steps) if st[0] not in ('note', 'fp', 'home') and st[3] is not None
                 and st[2] == zone and dist(pt, (st[3], st[4])) <= 8]
        if len(close) >= 3 and (best is None or len(close) > best[0]):
            best = (len(close), close[0], nid, nm, pt)
    if best:
        _, i, nid, nm, pt = best
        who_ = nm if nm.startswith('Innkeeper') else 'the innkeeper, ' + nm
        steps.insert(i, ('home', nid, zone, pt[0], pt[1], 'Set your hearthstone with ' + who_, None, None))


# Outside-the-portal steps for dungeon quests whose parts the data does not
# list as objectives: dungeon -> [(quest, area, x, y, text)]. Positions are the
# NPCs' own spawn points in the Forever data.
OUTSIDE_EXTRA = {
    'Maraudon': [
        (7067, 405, 28.15, 62.39, "kill the Nameless Prophet (he walks around here) for the Amulet of Spirits"),
        (7067, 405, 29.82, 60.3, "kill the khan Kolk, then use the Amulet of Spirits and kill his spirit for its gem"),
        (7067, 405, 29.05, 57.15, "kill the khan Gelk and his spirit the same way"),
        (7067, 405, 35.18, 60.2, "kill the khan Magra and his spirit the same way. The last two khans are inside"),
    ],
}

# Hand-researched walkthroughs for quests whose steps the data does not
# describe: quest id -> [(area, x, y, text, objective text)]. They replace the
# quest's generated "do" steps and go in just before its hand-in.
WALKTHROUGH = {
    # Wowhead Forever quest page and comments; warcraftmaps.com (22 Nov 2026).
    96018: [
        (16651, 46.0, 78.1, "Go into the big temple, up the ramp to the top floor, and click the Mana Sieve", "Mana Sieve"),
        (16651, 43.5, 34.2, "Use the Mana Sieve on floating mana orbs until you hold 4 Coalesced Mana Crystals (8 covers both pylons). At the western pylon, use the Pile of Pylon Parts from your bags", "Western"),
        (16651, 73.0, 23.3, "With 4 more crystals, use the Pile of Pylon Parts at the eastern pylon", "Eastern"),
    ],
}


def walkthroughs(ch):
    steps = ch['steps']
    for qid, parts in WALKTHROUGH.items():
        idx = next((i for i, st in enumerate(steps) if st[0] == 'turnin' and st[1] == qid), None)
        if idx is None: continue
        steps[:] = [st for st in steps if not (st[0] == 'do' and st[1] == qid)]
        idx = next(i for i, st in enumerate(steps) if st[0] == 'turnin' and st[1] == qid)
        for k, (az, x, y, text, ot) in enumerate(parts):
            steps.insert(idx + k, ('do', qid, az, x, y, text, ot, True))



# ---------------------------------------------------------------------------
# "Start at level X, takes you to about level Y" for every chapter.
# Quest rewards are the dataset's own Forever XP table. Experience per level
# is the classic formula, and the level penalty on rewards is the one the
# dataset's authors use. Kills are an allowance (eight same-level kills per
# kill-or-collect step; a dungeon run as about 67 solo kills' worth), so the
# result is an estimate and is worded as one.
# ---------------------------------------------------------------------------
def load_xp():
    import os
    out = {}
    for base in (os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), 'questiedb'),
                 os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), '..', 'data', 'questiedb')):
        d = os.path.join(base, 'support', 'Forever', 'QuestXP')
        if not os.path.isdir(d): continue
        for fn in ('xpDB-classic.lua', 'xpDB-traces.lua'):  # play traces last: they are what the game really gave
            p = os.path.join(d, fn)
            if not os.path.exists(p): continue
            for m in re.finditer(r'\[(\d+)\]\s*=\s*\{\s*(-?\d+)\s*,\s*(\d+)\s*\}', open(p, encoding='utf-8', errors='replace').read()):
                if int(m.group(2)) > 0 and int(m.group(3)) > 0:
                    out[int(m.group(1))] = (int(m.group(2)), int(m.group(3)))
        break
    return out

QXP = load_xp()
_by_level = collections.defaultdict(list)
for _l, _x in QXP.values(): _by_level[_l].append(_x)
XP_TYPICAL = {l: sorted(v)[len(v) // 2] for l, v in _by_level.items()}

def xp_to_next(L):
    diff = 0 if L <= 28 else 1 if L == 29 else 3 if L == 30 else 6 if L == 31 else 5 * (L - 30)
    return int(round((8 * L + diff) * (45 + 5 * L) / 100.0)) * 100

def scaled(xp, ql, L):
    return xp * max(1, min(10, 2 * (ql - L) + 20)) / 10.0

def level_span(ch, begin=None):
    accepts = [QUESTS[s[1]] for s in ch['steps'] if s[0] == 'accept' and s[1] in QUESTS]
    if ch.get('dungeon'):
        start = ch['lo']
        if accepts:
            rl = sorted(x.rl for x in accepts)
            start = max(start, min(ch['hi'], rl[(len(rl) * 6) // 10]))
    elif ch['lo'] <= 1:
        start = 1
    else:
        rl = sorted(x.rl for x in accepts) or [ch['lo']]
        start = max(rl[min(len(rl) - 1, (len(rl) * 6) // 10)], ch['at'] - 2, 1)
    if begin is not None: start = begin
    L, frac, known, guessed = int(start), start - int(start), 0, 0
    def gain(xp):
        nonlocal L, frac
        while xp > 0 and L < 60:
            need = xp_to_next(L) * (1 - frac)
            if xp >= need: xp -= need; L += 1; frac = 0.0
            else: frac += xp / xp_to_next(L); xp = 0
    for s in ch['steps']:
        x = QUESTS.get(s[1]) if isinstance(s[1], int) else None
        if s[0] == 'turnin' and x:
            if x.id in QXP: ql, xp = QXP[x.id]; known += 1
            else: ql, xp = x.ql, XP_TYPICAL.get(x.ql, 0); guessed += 1
            gain(scaled(xp, ql, L))
        elif s[0] == 'do' and x and s[5] and re.search(r'\b(Kill|Collect)\b', s[5]):
            gain(scaled(8 * (45 + 5 * x.ql), x.ql, L))
        elif s[0] == 'note' and len(s) > 3 and s[3] == 'run':
            gain(67 * (45 + 5 * L))
    return start, L + frac, known, guessed

def half(v):
    v = round(v * 2) / 2.0
    return ('%d' % v) if v == int(v) else ('%d.5' % int(v))

def level_words(start, end):
    a, b = half(start), half(min(end, 60))
    if a == b: return 'level %s, a short stop' % a
    return 'level %s to %s' % (a, b)


def lua(s):
    return '"' + str(s).replace('\\', '\\\\').replace('"', '\\"').replace('\n', ' ') + '"'


def fmt(v):
    return ('%.2f' % v).rstrip('0').rstrip('.')


def emit(side, chapters, path):
    out = ['-- Generated by tools/route.py from the QuestieDB Forever dataset (GPLv3 terms).',
           '-- Do not edit by hand: rebuild instead. Positions, levels and prerequisites',
           '-- come from that data; the order is worked out from where things are.',
           'local _, WF = ...',
           'local function S(t, q, az, x, y, text, objText, area)',
           '    return { t = t, q = q, az = az, x = x, y = y, text = text, objText = objText, area = area }',
           'end', '']
    # Every flight master this side can use, so the addon can send you by
    # air to the start of a chapter instead of pointing across the map.
    fms = []
    for zone in sorted(FLIGHT):
        if zone not in ZONES and zone != 493: continue
        for nid, nm, f, pt in FLIGHT[zone]:
            if side[0] in f: fms.append('    { az = %d, x = %s, y = %s, name = %s },' % (zone, fmt(pt[0]), fmt(pt[1]), lua(nm)))
    out += ['WF:AddFlightMasters(%s, {' % lua(side)] + fms + ['})', '']
    for ch in chapters:
        if not ch['steps']: continue
        out.append('WF:AddGuide({')
        out.append('    key = %s, gen = true, faction = %s, levels = { %d, %d }, cont = %s,' % (
            lua(ch['key']), lua(side), ch['lo'], ch['hi'], lua(ch['cont'])))
        out.append('    ord = { EK = %d, K = %d },' % (ch['ordEK'], ch['ordK']))
        if ch.get('races'): out.append('    races = { %s },' % ', '.join('%s = true' % r for r in ch['races']))
        if ch.get('dungeon'): out.append('    dungeon = true,')
        out.append('    title = %s,' % lua(ch['title']))
        if ch.get('titles'): out.append('    titles = { EK = %s, K = %s },' % (lua(ch['titles'].get('EK', ch['title'])), lua(ch['titles'].get('K', ch['title']))))
        if 'from' in ch: out.append('    from = %d, to = %s,' % (ch['from'], fmt(ch['to'])))
        out.append('    steps = {')
        # Objectives close together share an "area", so the window can list
        # the other quests you can work on in the same spot.
        areas, centres = {}, []
        for n, s in enumerate(ch['steps']):
            if s[0] != 'do' or s[3] is None: continue
            for k, (z, cx, cy) in enumerate(centres):
                if z == s[2] and dist((cx, cy), (s[3], s[4])) <= 6:
                    areas[n] = k; break
            else:
                centres.append((s[2], s[3], s[4])); areas[n] = len(centres) - 1
        count = collections.Counter(areas.values())
        for n, s in enumerate(ch['steps']):
            if s[0] == 'note':
                out.append('        { t = "note", text = %s, name = %s, %s, area = %s },' % (
                    lua(s[1]), lua(s[2]), 'gate = true' if s[3] == 'gate' else 'run = true', lua(ch['key'])))
                continue
            t, qid, az, x, y, text, objtext, multi = s
            if t == 'post':
                out.append('        { t = "do", q = %d, post = true, az = %d, x = %s, y = %s, objText = %s, text = %s },' % (
                    qid, az, fmt(x), fmt(y), lua(objtext), lua(text)))
                continue
            if t == 'goto':
                out.append('        { t = "goto", needq = %d, az = %d, x = %s, y = %s, r = 15, text = %s },' % (qid, az, fmt(x), fmt(y), lua(text)))
                continue
            if t in ('fp', 'home'):
                out.append('        { t = %s, %s = %d, az = %d, x = %s, y = %s, text = %s },' % (
                    lua(t), 'fp' if t == 'fp' else 'inn', qid, az, fmt(x), fmt(y), lua(text)))
                continue
            if x is None:
                out.append('        { t = %s, q = %d, text = %s, after = true, area = %s },' % (lua(t), qid, lua(text), lua(ch['key'])))
                continue
            if ch.get('dungeon') and t == 'turnin':
                out.append('        { t = "turnin", q = %d, az = %d, x = %s, y = %s, text = %s, after = true },' % (
                    qid, az, fmt(x), fmt(y), lua(text)))
                continue
            ot = lua(objtext) if (objtext and multi) else None
            ar = ('"a%d"' % areas[n]) if (n in areas and count[areas[n]] > 1) else None
            line = '        S(%s, %d, %d, %s, %s, %s%s)' % (lua(t), qid, az, fmt(x), fmt(y), lua(text),
                                                         (', %s, %s' % (ot or 'nil', ar)) if ar else ((', ' + ot) if ot else ''))
            out.append(line + ',')
        out.append('    },')
        out.append('})')
        out.append('')
    open(path, 'w', encoding='utf-8').write('\n'.join(out))


USED = {'Alliance': set(), 'Horde': set()}
DROPPED, REMAIN = {}, {}
report = []
for side in ('Alliance', 'Horde'):
    chapters = plan(side)
    home_cont = 'EK' if side == 'Alliance' else 'K'
    def order(home):
        """Starting zones first. After that always the visit whose quests come
        into level next; among visits within two levels of each other, stay on
        the continent you are already on rather than sailing back and forth."""
        start = sorted((c for c in chapters if c['races']), key=lambda c: (0 if c['cont'] == home else 1, c['lo'], c['name']))
        rest = [c for c in chapters if not c['races']]
        out, cur = list(start), home
        while rest:
            m = min(c['at'] for c in rest)
            nxt = min((c for c in rest if c["at"] <= m + WINDOW),
                      key=lambda c: (0 if c['cont'] == cur else 1, c['at'], c['lo'], c['name']))
            rest.remove(nxt)
            out.append(nxt)
            cur = nxt['cont']
        # Zones asked for at a set point in the route, whatever their quest
        # levels would suggest: put in front of the first visit on the same
        # continent that would otherwise start about there.
        for zone, lvl in START_AT.items():
            for c in [c for c in out if c['zone'] == zone and not c['races']]:
                out.remove(c)
                i = next((i for i, o in enumerate(out) if not o['races'] and o['cont'] == c['cont'] and o['at'] >= lvl - 1),
                         next((i for i, o in enumerate(out) if not o['races'] and o['at'] >= lvl - 1), len(out)))
                out.insert(i, c)
        return out
    canon = order(home_cont)
    other = order('K' if home_cont == 'EK' else 'EK')
    for i, ch in enumerate(canon): ch['ordEK' if home_cont == 'EK' else 'ordK'] = i + 1
    for i, ch in enumerate(other): ch['ordK' if home_cont == 'EK' else 'ordEK'] = i + 1
    done_by_race = {}
    done, carried = set(), {}
    for i, ch in enumerate(canon):
        later = {}
        for c in canon[i + 1:]:
            if not c['races'] or c['races'] == ch['races']:
                later.setdefault(c['zone'], c['lo'])
        if ch['races']:
            # Starting zones run side by side: each race group keeps its own history.
            d, c = done_by_race.setdefault(tuple(ch['races']), (set(), {}))
            ch['steps'] = simulate(ch, side, d, c, later)
            done.update(d)
            carried.update(c)
        else:
            ch['steps'] = simulate(ch, side, done, carried, later)
        walkthroughs(ch)
        services(ch, side)
        ch['key'] = 'G-%s-%d-%d' % (side[0], ch['zone'], ch['lo'])
        ch['title'] = '%s (%d-%d)' % (ch['name'], ch['lo'], ch['hi'])
        nq = len({s[1] for s in ch['steps'] if s[0] == 'accept'})
        report.append('%-9s %-28s %2d-%2d at %2d %s %3d quests %3d steps  fp %d inn %d %s' % (side, ch['name'], ch['lo'], ch['hi'], ch['at'], ch['cont'], nq, len(ch['steps']),
            sum(1 for s in ch['steps'] if s[0] == 'fp'), sum(1 for s in ch['steps'] if s[0] == 'home'), ','.join(ch['races'] or [])))
    # Dungeon stops
    for name, areas, lo, hi, who_ in DUNGEONS:
        if side[0] not in who_: continue
        qs = [x for x in QUESTS.values() if x.dungeon and x.dungeon[0] == name and fits(x, side) and not x.classes
              and x.id not in DROPPED]
        # Several quests with one name are per-class or per-race variants the
        # data cannot tell apart (the end-game armour-set chain, mostly):
        # picking them all up would fill the log with ones you cannot do.
        names_ = collections.Counter(x.name for x in qs)
        qs = [x for x in qs if names_[x.name] == 1 or x.classes]
        steps = [('note', 'Dungeon stop: %s (levels %d-%d). "Run it" to pick up its quests, or Skip to pass on it.' % (name, lo, hi), name, 'gate')]
        got, have = set(), []
        order_z = {c['zone']: i for i, c in enumerate(canon)}
        picks = []
        changed = True
        while changed:  # chains inside the dungeon set
            changed = False
            for x in sorted(qs, key=lambda x: x.id):
                if x.id in got: continue
                if x.pre_any and not any(p in done or p in got for p in x.pre_any): continue
                if any(p not in done and p not in got for p in x.pre_all): continue
                if x.pre_any and any(p in got for p in x.pre_any) and not any(p in done for p in x.pre_any): continue
                if any(p in got for p in x.pre_all): continue
                spots = [(z, giver_in(x, z)) for z in ZONES if giver_in(x, z)]
                spots = [sp for sp in spots if sp[1][3] != 'item']
                # Handed in inside the dungeon is fine as long as it starts outside.
                if not ender_zones(x) and not any(z in DUNGEON_OF for _, _, _, sp in x.enders for z in sp): continue
                if not spots: continue
                z, gv = spots[0]
                picks.append((ZONES[z][1], z, x, gv))
                got.add(x.id); have.append(x); USED[side].add(x.id); changed = True
        # Work that is outside the instance portal comes before grouping: you
        # can do it alone with the arrow, and a dungeon group may not wait
        # for it. Only objectives the game tracks by name, so each step can
        # tick itself off.
        outside, posts = [], []
        for x in have:
            for t in x.targets:
                where = {z: pt for z, pt in t[2].items()}
                if not where or not t[1]: continue
                if any(z in DUNGEON_OF or pt is None for z, pt in where.items()): continue
                # The NPC you hand in to is the end of the quest, not a first
                # step: that part comes after the run (use what you found on them).
                if any(kind == 'npc' and i in t[4] for kind, i, _, _ in x.enders):
                    zp = next((z for z in where if z in ZONES), None)
                    if zp is not None:
                        posts.append(('post', x.id, zp, where[zp][0], where[zp][1],
                                      'After the run, in %s: go to %s for the last part' % (ZONES[zp][0], t[0].split(' ', 1)[-1].replace('to ', '', 1) if t[0].startswith('Talk') else t[0].split(' ', 1)[-1]), t[1], True))
                    continue
                z = next((z for z in where if z in ZONES), None)
                if z is None: continue
                outside.append((z, where[z], ('do', x.id, z, where[z][0], where[z][1],
                                              'Before you group up, in %s: %s' % (ZONES[z][0], t[0]), t[1], True)))
        # Hand-researched outside work the data has no objectives for. These
        # are written in the order they must be done, so they keep it.
        extras = []
        for qid, z, px, py, text in OUTSIDE_EXTRA.get(name, []):
            if qid in got:
                extras.append(('goto', qid, z, px, py, 'Before you group up, in %s: %s' % (ZONES[z][0], text), None, None))
        n_out = len(outside) + len(extras)
        # One tour: other zones first, the zone with the outside work last,
        # and inside each zone always the nearest thing next. A quest's
        # outside step never comes before its pick-up.
        items = [(z, (gv[0], gv[1]), ('accept', x.id, z, gv[0], gv[1], 'In %s: talk to %s' % (ZONES[z][0], gv[2]), None, None))
                 for cont_, z, x, gv in picks] + outside
        work_zones = collections.Counter(z for z, _, _ in outside)
        home = work_zones.most_common(1)[0][0] if work_zones else None
        zone_order = sorted({z for z, _, _ in items}, key=lambda z: (z == home, ZONES[z][1], z))
        for z in zone_order:
            todo_ = [it for it in items if it[0] == z]
            work = [it[1] for it in todo_ if it[2][0] != 'accept']
            if work:
                cx, cy = sum(p[0] for p in work) / len(work), sum(p[1] for p in work) / len(work)
                here = max((it[1] for it in todo_ if it[2][0] == 'accept'), key=lambda p: dist(p, (cx, cy)), default=work[0])
            else:
                here = todo_[0][1]
            taken = set()
            while todo_:
                ok = [it for it in todo_ if it[2][0] == 'accept' or it[2][1] in taken
                      or not any(o[2][0] == 'accept' and o[2][1] == it[2][1] for o in todo_)]
                nxt = min(ok or todo_, key=lambda it: (dist(here, it[1]), it[2][1]))
                todo_.remove(nxt)
                here = nxt[1]
                if nxt[2][0] == 'accept': taken.add(nxt[2][1])
                steps.append(nxt[2])
        steps += extras
        # Quests you can only get at the dungeon itself: name them, since
        # an addon cannot lead you to anything inside an instance.
        inside = []
        for x in sorted(qs, key=lambda x: x.id):
            if x.id in got: continue
            at_door = any(z in DUNGEON_OF for _, _, _, sp in x.givers for z in sp) or \
                (x.givers and any(z in DUNGEON_OF for _, _, _, sp in x.enders for z in sp))
            if at_door and x.name not in inside: inside.append(x.name)
        more = (' Quests you pick up at or inside the dungeon: ' + ', '.join(inside[:6]) + '.') if inside else ''
        lead = 'Everything outside the dungeon is done. ' if n_out else ''
        steps.append(('note', '%sFind a group and run %s. Click Skip when the run is over.%s' % (lead, name, more), name, 'run'))
        extra = have
        for x in sorted(have, key=lambda x: x.id):
            steps.append(('do', x.id, None, None, None, x.text or ('Complete ' + x.name), None, None))
        steps += posts
        for x in sorted(have, key=lambda x: x.id):
            ez = [(z, ender_in(x, z)) for z in ender_zones(x)]
            ez = [(z, e) for z, e in ez if e]
            if ez:
                z, e = ez[0]
                steps.append(('turnin', x.id, z, e[0], e[1], ('In %s: talk to %s' % (ZONES[z][0], e[2])) if z in ZONES else 'Talk to ' + e[2], None, None))
        tier = 1 + lo // 10
        ch = dict(zone=0, lo=lo, hi=hi, cont='D', races=None, name=name, steps=steps, dungeon=True,
                  key='G-%s-D-%s' % (side[0], re.sub(r'[^A-Za-z]', '', name)), title='Dungeon: %s (%d-%d)' % (name, lo, hi))
        # after the last chapter that starts at or below the dungeon's low level
        for k in ('ordEK', 'ordK'):
            # right after the first chapter that takes you into its level range
            seq = sorted((c for c in chapters if not c.get('dungeon') and not c['races']), key=lambda c: c[k])
            # A dungeon stop comes straight after the first zone visit that
            # brings you into its level range, so none is passed by.
            anchor = next((c for c in seq if c['at'] >= lo), seq[-1])
            ch[k] = anchor[k]
        chapters.append(ch)
        report.append('%-9s Dungeon %-20s %2d-%2d  %3d quests, %d steps outside the portal' % (side, name, lo, hi, len(have), n_out))
    # Place each dungeon stop by the level ladder: straight after the zone
    # visit that leaves you at least a level into its range (and never past
    # it). Before, stops were hung on quest levels and often came too late.
    for k in ('ordEK', 'ordK'):
        zones_ = sorted((c for c in chapters if not c.get('dungeon')), key=lambda c: c[k])
        ends_, Lb = {}, [None]
        todo_d = sorted((c for c in chapters if c.get('dungeon')), key=lambda d: d['lo'])
        def place(before, last=None):
            # every stop you are now a level into goes in here; its own
            # experience counts towards what comes next
            n = 0
            for d in list(todo_d):
                if last is None and Lb[0] < min(d['lo'] + 0.5, d['hi']): continue
                n += 1
                d[k] = (before[k] - 1 + 0.01 * n) if before is not None else last[k] + 0.01 * n
                Lb[0] = max(Lb[0], level_span(d, max(Lb[0], d['lo']))[1])
                todo_d.remove(d)
        prev = None
        for c in zones_:
            if c['races']:
                ends_[tuple(c['races'])] = level_span(c, ends_.get(tuple(c['races']), 1.0))[1]
                continue
            if Lb[0] is None: Lb[0] = sum(ends_.values()) / max(1, len(ends_)) if ends_ else 1.0
            place(c)
            if int(Lb[0]) <= c['hi'] + 2: Lb[0] = max(Lb[0], level_span(c, Lb[0])[1])
            prev = c
        if Lb[0] is None: Lb[0] = 1.0
        place(None, prev or zones_[-1])
    # final numbering: dungeon stops slot in just after their anchor chapter
    for k in ('ordEK', 'ordK'):
        seq = sorted(chapters, key=lambda c: (c[k], 1 if c.get('dungeon') else 0, c['lo']))
        for i, c in enumerate(seq): c[k + '_n'] = i + 1
    for c in chapters:
        c['ordEK'], c['ordK'] = c['ordEK_n'], c['ordK_n']
    chapters.sort(key=lambda c: c['ordEK' if home_cont == 'EK' else 'ordK'])
    # One ladder down the route: each chapter starts at the level the one
    # before it left you at. Starting zones run side by side, one ladder per
    # race; the shared route starts from where they end on average. A chapter
    # you would already be past by then is marked as a side trip. The order
    # differs by home continent, so the ladder is worked out for both.
    for k in ('EK', 'K'):
        ends, L = {}, None
        for c in sorted(chapters, key=lambda c: c['ord' + k]):
            if not c['steps']: continue
            if c['races']:
                st, en, kn, gu = level_span(c, ends.get(tuple(c['races']), 1.0))
                ends[tuple(c['races'])] = en
                past = False
            else:
                if L is None: L = sum(ends.values()) / max(1, len(ends)) if ends else 1.0
                past = int(L) > (c['hi'] if c.get('dungeon') else c['hi'] + 2)
                if past: st, en, kn, gu = level_span(c)
                else:
                    st, en, kn, gu = level_span(c, L)
                    L = max(L, en)
            if c.get('dungeon'):
                words = ('you will be past it, levels %d-%d' % (c['lo'], c['hi'])) if past else 'run it around level %s' % half(min(st, 60))
            else:
                words = ('side trip, levels %d-%d' % (c['lo'], c['hi'])) if past else level_words(st, en)
            c.setdefault('titles', {})[k] = '%s%s: %s' % ('Dungeon: ' if c.get('dungeon') else '', c['name'], words)
            if k == home_cont:
                c['from'], c['to'], c['title'] = st, en, c['titles'][k]
                report.append('%-9s SPAN %-34s %s start %5.2f to %5.2f  (xp known for %d quests, typical used for %d)' % (side, c['name'], 'PAST' if past else '    ', st, en, kn, gu))
    emit(side, chapters, '%s/Gen_%s.lua' % (OUT, side))
    json.dump([dict(key=c['key'], title=c['title'], steps=c['steps'], races=c.get('races')) for c in chapters],
              open('%s/gen_%s.json' % (OUT, side), 'w'))

# Why chains broke: follow each unmet prerequisite to its root.
def root_cause(qid, seen=()):
    x = QUESTS.get(qid)
    if not x:
        q = Q.get(str(qid))
        if not q: return 'unknown quest %d' % qid
        if qid in HIDDEN: return 'hidden'
        return 'filtered (repeatable, profession, reputation, event...)'
    if 'no longer available' in str(x.text or '').lower(): return 'the data itself says this quest is no longer in the game'
    if x.scarce: return 'scarce drop: ' + x.scarce
    if x.elite: return 'elite'
    if not x.givers: return 'no giver in data'
    zs = {z for _, _, _, sp in x.givers for z, p in sp.items() if p}
    if not zs: return 'giver has no position'
    if not any(z in ZONES for z in zs): return 'giver outside routed zones: ' + ','.join(DB['zones'].get(str(z), str(z)) for z in sorted(zs))[:60]
    why = DROPPED.get(qid, '')
    m = re.search(r'pre(?:all)? ([\d,]+)', why)
    if m and qid not in seen:
        return root_cause(int(m.group(1).split(',')[0]), seen + (qid,))
    return why or 'band mismatch (ql %d in %s)' % (x.ql, ','.join(ZONES[z][0] for z in zs if z in ZONES))
roots = collections.Counter()
for i, why in DROPPED.items():
    m = re.search(r'pre(?:all)? ([\d,]+)', why)
    r = root_cause(int(m.group(1).split(',')[0]), (i,)) if m else why
    roots[re.sub(r'\d+(\.\d+)?', '#', r) if not r.startswith('giver outside') else r] += 1
print('\n'.join('%4d %s' % (n, r) for r, n in roots.most_common(40)))
open(OUT + '/report.txt', 'w').write('\n'.join(report) + '\n\nDropped:\n' + '\n'.join(
    '%d %s (%d): %s' % (i, QUESTS[i].name, QUESTS[i].ql, why) for i, why in sorted(DROPPED.items())))
print('\n'.join(report))
print('dropped', len(DROPPED), 'hidden', len(HIDDEN), 'quests considered', len(QUESTS))

if len(sys.argv) > 4:
    # debugging aid: why did these roots never enter a pool?
    seen = collections.Counter()
    for i, why in DROPPED.items():
        m = re.search(r'pre(?:all)? ([\d,]+)', why)
        if not m: continue
        r = int(m.group(1).split(',')[0])
        while True:
            w = DROPPED.get(r, '')
            m2 = re.search(r'pre(?:all)? ([\d,]+)', w)
            if not m2: break
            r = int(m2.group(1).split(',')[0])
        x = QUESTS.get(r)
        if x and r not in DROPPED and not x.elite:
            zs = {z for _, _, _, sp in x.givers for z, p in sp.items() if p}
            if any(ZONES.get(z, ('',))[0] == sys.argv[4] for z in zs): seen[r] += 1
    for r, n in seen.most_common(25):
        x = QUESTS[r]
        print(r, n, x.name, 'ql', x.ql, 'rl', x.rl, 'fac', x.faction, 'races', x.races, 'cls', x.classes, 'sort', x.sort, 'used', r in USED['Alliance'], r in USED['Horde'],
              'givers', [(k, i, list(sp.keys())) for k, i, rec, sp in x.givers][:3], 'dungeon', bool(x.dungeon))
