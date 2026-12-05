#!/usr/bin/env python3
"""Elite (group) quests.

The quest dataset does not say which quests the game types Elite: it only
gives a mob's rank, and a quest can be Elite with no elite kill in its text
(shards on the ground among giants, an elite called up by clicking a tree).
elite_quests.txt is that list, taken from public sources. This script

  * matches each row to quest IDs in the dataset (same name, same level),
  * with --write ADDON puts the IDs in Guides/Tuning.lua (WF:AddElite), which
    is what the addon goes by: an elite quest is not picked up, and one you
    carry is not routed, unless "I have a group" is ticked,
  * reports every chapter that picks one up, and every zone chapter that picks
    up a quest typed Dungeon.

    python3 elite.py [--write ADDON_DIR]
"""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.environ.get('WF_DATA', '/home/claude/data/forever.json')
DB = json.load(open(DATA))
Q, NPC = DB['quests'], DB['npcs']

ALLI = 1 + 4 + 8 + 64 + 2 ** 32
HORDE = 2 + 16 + 32 + 128 + 2 ** 33


def norm(s):
    return re.sub(r'[^a-z0-9]+', ' ', (s or '').lower().replace('’', "'")).strip()


def side_ok(q, side):
    m = q.get('requiredRaces') or 0
    if not m or side == 'both': return True
    if side == 'Alliance': return bool(m & ALLI)
    if side == 'Horde': return bool(m & HORDE)
    return True


def rows():
    for line in open(os.path.join(HERE, 'elite_quests.txt'), encoding='utf-8'):
        line = line.strip()
        if not line or line.startswith('#'): continue
        lv, zone, side, typ, name = [p.strip() for p in line.split('|', 4)]
        yield int(lv), zone, side, typ, name


WORK = re.compile(r'\b(kill|slay|destroy|defeat|escort|protect|hunt)', re.I)


def score(q):
    """How much a quest looks like the fight (not the errand) of a chain."""
    sc = 0
    obj = q.get('objectives') or []
    if q.get('triggerEnd'): sc += 3
    if any(part for part in obj): sc += 2
    for e in (obj[0] if obj and obj[0] else []):
        n = NPC.get(str(e[0])) if isinstance(e, list) and e else None
        if n and n.get('rank') == 1: sc += 3; break
    if WORK.search(' '.join(q.get('objectivesText') or [])): sc += 2
    return sc


def resolve():
    """The page has one row per quest. Several quests of a chain share a name
    and a level, so a name listed once at a level where the dataset has four
    quests means one of the four: the one that is a fight. When that cannot
    be told, none is taken and the row is reported."""
    by = {}
    for k, v in Q.items():
        by.setdefault(norm(v.get('name')), []).append(int(k))
    groups = {}
    for lv, zone, side, typ, name in rows():
        groups.setdefault((norm(name), lv), []).append((zone, side, typ, name))
    ids, missing, loose, unsure = {}, [], [], []
    for (nm, lv), rs in groups.items():
        zone, name = rs[0][0], rs[0][3]
        typ = 'Dungeon' if any(r[2] == 'Dungeon' for r in rs) else ('Escort' if all(r[2] == 'Escort' for r in rs) else 'Elite')
        same = sorted({i for r in rs for i in by.get(nm, []) if side_ok(Q[str(i)], r[1])})
        hit = [i for i in same if Q[str(i)].get('questLevel') == lv]
        if not hit and same:
            # the page's level and the dataset's can differ by a level or two
            hit = [i for i in same if abs((Q[str(i)].get('questLevel') or 0) - lv) <= 2]
            if hit: loose.append((lv, zone, name, [(i, Q[str(i)].get('questLevel')) for i in hit]))
        if not hit:
            missing.append((lv, zone, rs[0][1], typ, name, [(i, Q[str(i)].get('questLevel')) for i in same]))
            continue
        if len(hit) > len(rs):
            ranked = sorted(hit, key=lambda i: -score(Q[str(i)]))
            n = len(rs)
            if score(Q[str(ranked[n - 1])]) > score(Q[str(ranked[n])]):
                hit = ranked[:n]
            else:
                unsure.append((lv, zone, name, len(rs), [(i, score(Q[str(i)])) for i in ranked]))
                continue
        for i in hit: ids[i] = (typ, lv, zone, name)
    return ids, missing, loose, unsure


def chapters(path):
    """[(key, title, is_dungeon, [(quest id, flagged elite)])] of a guide file"""
    out, cur = [], None
    for line in open(path, encoding='utf-8'):
        m = re.search(r'^\s*key = "([^"]+)"', line)
        if m:
            cur = [m.group(1), '', False, []]
            out.append(cur)
        if not cur: continue
        m = re.search(r'^\s*title = "([^"]*)"', line)
        if m: cur[1] = m.group(1)
        if re.search(r'^\s*dungeon = true', line): cur[2] = True
        m = re.search(r'S\("accept", (\d+),', line) or re.search(r't = "accept", q = (\d+)', line)
        if m: cur[3].append((int(m.group(1)), 'elite = true' in line))
    return out


def main():
    ids, missing, loose, unsure = resolve()
    elite = sorted(i for i, v in ids.items() if v[0] == 'Elite')
    print('%d rows -> %d quest ids typed Elite, %d Dungeon/Escort; %d matched on a nearby level; %d not in the dataset; %d left out as unsure' % (
        sum(1 for _ in rows()), len(elite), len(ids) - len(elite), len(loose), len(missing), len(unsure)))
    for u in unsure: print('   unsure which of a chain (%d %s | %s, %d listed): %s' % u)
    for m in missing: print('   not found: %d %s | %s | %s (same name at: %s)' % (m[0], m[1], m[4], m[3], m[5] or 'none'))
    for l in loose: print('   level differs: %d %s | %s -> %s' % l)
    addon = sys.argv[sys.argv.index('--write') + 1] if '--write' in sys.argv else '/home/claude/Wayfarer'
    for f in ('Gen_Alliance.lua', 'Gen_Horde.lua'):
        path = os.path.join(addon, 'Guides', f)
        if not os.path.exists(path): continue
        print(f)
        for key, title, dng, acc in chapters(path):
            for q, flagged in acc:
                if q in ids and ids[q][0] == 'Elite' and not dng:
                    print('   elite quest %s: %d %s (%s)%s' % ('marked in' if flagged else 'in', q, ids[q][3], title,
                                                              '' if flagged else '  <- handled by the list'))
                elif q in ids and ids[q][0] == 'Dungeon' and not dng:
                    print('   DUNGEON quest in a zone chapter: %d %s (%s)' % (q, ids[q][3], title))
    if '--write' in sys.argv:
        path = os.path.join(addon, 'Guides', 'Tuning.lua')
        src = open(path, encoding='utf-8').read()
        lines = ['-- ELITE-BEGIN (written by tools/qdb/elite.py from elite_quests.txt; do not edit by hand)',
                 'WF:AddElite({']
        row = []
        for i in elite:
            row.append(str(i))
            if len(row) == 12:
                lines.append('    ' + ', '.join(row) + ','); row = []
        if row: lines.append('    ' + ', '.join(row) + ',')
        lines += ['})', '-- ELITE-END']
        blockre = re.compile(r'-- ELITE-BEGIN.*?-- ELITE-END', re.S)
        text = '\n'.join(lines)
        if blockre.search(src):
            src = blockre.sub(lambda m: text, src)
        else:
            src = src.rstrip('\n') + '\n\n' + HEAD + text + '\n'
        open(path, 'w', encoding='utf-8').write(src)
        print('wrote %d ids to %s' % (len(elite), path))


HEAD = '''---------------------------------------------------------------------------
-- Elite quests
---------------------------------------------------------------------------
-- Quests the game types Elite: group quests. The quest data cannot tell
-- (Celastrus the Bitter was routed to a solo warrior; Luck Be With You sends
-- you among elite giants for shards on the ground), so the list is kept from
-- public sources in tools/qdb/elite_quests.txt. The route leaves these alone
-- unless "I have a group" is ticked in the settings (see WF:EliteQuest).
'''

if __name__ == '__main__':
    main()
