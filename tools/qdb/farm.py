#!/usr/bin/env python3
"""Writes Guides/Farm.lua: looping gathering routes (mining for now).

Each route is a pin-only chapter of goto steps (loop = true): the engine
starts it at the waypoint nearest you and goes round and round until you
choose another chapter or type /wf farm off.

How a route is made, from public data only:
  * Ore vein spawn points per zone: the QuestieDB Forever dataset (objects).
  * Veins closer than RADIUS yards share one waypoint (the vein nearest the
    middle of the group, so the point is on ground where a vein can stand).
  * The waypoints are ordered into a closed loop: nearest neighbour, then
    2-opt until no swap shortens it.
  * A waypoint with a single vein that costs a long detour is dropped.
Zone sizes in yards (for distances): Winterspring and Eastern Plaguelands
from the Classic map data; Mount Hyjal measured from Blake's own logs
(about 34.5 yd per 1% x and 23 yd per 1% y).

Notes in the tips come from: Method's Forever mining routes guide (Mount
Hyjal: 275 skill, 300 for Heavy Thorium; Mourning's Rest disease mobs; the
demons in the middle of Dae'Gun), the Warcraft Wiki Forever mining page
(Small Thorium 245, Rich Thorium 275, Heavy Thorium 300).

    python3 farm.py ADDON_DIR
"""
import json, math, os, sys

DB = json.load(open(os.environ.get('WF_DATA', '/home/claude/data/forever.json')))
O = DB['objects']

RADIUS = 100        # yards: veins this close share a waypoint
DETOUR = 700        # yards: a lone vein costing more than this is left out

ROUTES = [
    dict(key='mine-hyjal', zone=616, title='Mining loop: Mount Hyjal (Thorium)',
         size=(3450, 2300), ores={566779: 'Heavy Thorium'},
         tip='Needs Mining 275 to mine here, 300 for Heavy Thorium (Rich Thorium grows here too). Heavy Thorium Ore is smelted only at a Molten '
             'Foundry. Careful in Mourning\'s Rest (the Fleshflayer Raveners\' disease slows you) and in the middle '
             'of Dae\'Gun (patrolling Doomguards).'),
    dict(key='mine-winterspring', zone=618, title='Mining loop: Winterspring (Thorium, Truesilver, Mithril)',
         size=(7100, 4733), ores={175404: 'Rich Thorium', 324: 'Small Thorium', 2047: 'Truesilver',
                                  2040: 'Mithril', 1734: 'Gold'},
         tip='Small Thorium needs Mining 245, Rich Thorium 275. Veins in the caves and gorges count too: '
             'watch for the demons in Darkwhisper Gorge.'),
    dict(key='mine-epl', zone=139, title='Mining loop: Eastern Plaguelands (Thorium, Truesilver, Mithril)',
         size=(4031.25, 2687.5), ores={175404: 'Rich Thorium', 324: 'Small Thorium', 2047: 'Truesilver',
                                       2040: 'Mithril', 1734: 'Gold'},
         tip='Small Thorium needs Mining 245, Rich Thorium 275. The same spots can hold any of these ores.'),
]


def points(route):
    pts = []
    for oid in route['ores']:
        for p in (O[str(oid)].get('spawns') or {}).get(str(route['zone']), []):
            if isinstance(p, list) and len(p) >= 2 and p[0] >= 0:
                pts.append((p[0], p[1]))
    # the same spot listed for several ores is one spot
    uniq = []
    for p in pts:
        if not any(abs(p[0] - q[0]) < 0.3 and abs(p[1] - q[1]) < 0.3 for q in uniq):
            uniq.append(p)
    return uniq


def yd(route, a, b):
    w, h = route['size']
    return math.hypot((a[0] - b[0]) * w / 100, (a[1] - b[1]) * h / 100)


def clusters(route, pts):
    left = list(pts)
    out = []
    while left:
        # the densest spot first
        best = max(left, key=lambda p: sum(1 for q in left if yd(route, p, q) <= RADIUS))
        group = [q for q in left if yd(route, best, q) <= RADIUS]
        cx = sum(q[0] for q in group) / len(group)
        cy = sum(q[1] for q in group) / len(group)
        mid = min(group, key=lambda q: yd(route, q, (cx, cy)))
        out.append(dict(p=mid, n=len(group)))
        left = [q for q in left if q not in group]
    return out


def loop_len(route, order):
    return sum(yd(route, order[i]['p'], order[(i + 1) % len(order)]['p']) for i in range(len(order)))


def tsp(route, wps):
    start = min(wps, key=lambda w: (w['p'][1], w['p'][0]))
    order, left = [start], [w for w in wps if w is not start]
    while left:
        nxt = min(left, key=lambda w: yd(route, order[-1]['p'], w['p']))
        order.append(nxt)
        left.remove(nxt)
    improved = True
    while improved:
        improved = False
        n = len(order)
        for i in range(n - 1):
            for j in range(i + 2, n if i > 0 else n - 1):
                a, b = order[i]['p'], order[i + 1]['p']
                c, d = order[j]['p'], order[(j + 1) % n]['p']
                if yd(route, a, c) + yd(route, b, d) < yd(route, a, b) + yd(route, c, d) - 0.01:
                    order[i + 1:j + 1] = reversed(order[i + 1:j + 1])
                    improved = True
    return order


def prune(route, order):
    changed = True
    while changed and len(order) > 3:
        changed = False
        for i, w in enumerate(order):
            if w['n'] > 1: continue
            prev, nxt = order[i - 1]['p'], order[(i + 1) % len(order)]['p']
            cost = yd(route, prev, w['p']) + yd(route, w['p'], nxt) - yd(route, prev, nxt)
            if cost > DETOUR:
                del order[i]
                changed = True
                break
    return order


def lua(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


def main():
    out = ['-- Gathering loops, written by tools/qdb/farm.py. Do not edit by hand.',
           '-- Vein spawns from the QuestieDB Forever dataset. Only on when chosen (chapter picker or /wf farm).',
           'local _, WF = ...', 'local TIP', '']
    report = []
    for r in ROUTES:
        pts = points(r)
        order = prune(r, tsp(r, clusters(r, pts)))
        covered = sum(w['n'] for w in order)
        length = loop_len(r, order)
        report.append('%s: %d veins, %d waypoints covering %d, loop %.0f yd' % (r['key'], len(pts), len(order), covered, length))
        out.append('TIP = %s' % lua(r['tip'] + ' The loop goes round until you pick another chapter or type /wf farm off.'))
        for faction, suffix in (('Alliance', 'A'), ('Horde', 'H')):
            out.append('WF:AddGuide({')
            out.append('    key = %s, faction = %s, pinOnly = true, loop = true, farm = %s,' % (
                lua('FARM-%s-%s' % (r['key'], suffix)), lua(faction), lua(r['key'])))
            out.append('    levels = { 1, 60 }, ord = { EK = 1000, K = 1000 },')
            out.append('    title = %s,' % lua(r['title']))
            out.append('    steps = {')
            n = len(order)
            for i, w in enumerate(order):
                text = 'Mining %d/%d: %s' % (i + 1, n, '%d vein spots around here' % w['n'] if w['n'] > 1 else 'a vein spot here')
                out.append('        { t = "goto", az = %d, x = %.2f, y = %.2f, r = 35, text = %s, tip = TIP },' % (
                    r['zone'], w['p'][0], w['p'][1], lua(text)))
            out.append('    },')
            out.append('})')
            out.append('')
    path = os.path.join(sys.argv[1], 'Guides', 'Farm.lua')
    open(path, 'w').write('\n'.join(out) + '\n')
    print('wrote', path)
    for line in report: print(' ', line)


if __name__ == '__main__':
    main()
