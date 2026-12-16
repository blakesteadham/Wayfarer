#!/usr/bin/env python3
"""Writes Guides/Farm.lua: looping gathering routes (mining for now).

Each route is one continuous closed line round a zone, the way Zygor's
gathering routes work: a pin-only chapter (loop = true) with a single "farm"
step and the line in `path`. The engine draws the whole line on the world
map and the minimap, and the arrow aims a little way ahead of where you are
on it, so you just follow the line and mine what your minimap shows.

How a route is made, from public data only:
  * Ore vein spawn points per zone: the QuestieDB Forever dataset (objects).
  * Veins within RADIUS yards are grouped; each group is a corner of the line
    (the middle of the group).
  * The corners are ordered into a closed loop: nearest neighbour, then 2-opt
    until no swap shortens it (so the line never crosses itself needlessly).
  * A corner with a single vein that costs a long detour is dropped.
  * Corners whose veins are all within COVER yards of the line without them
    are taken out, so the line runs smoothly past veins instead of zigzagging
    to each one (they still show on the minimap with Find Minerals).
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
import numpy as np

DB = json.load(open(os.environ.get('WF_DATA', '/home/claude/data/forever.json')))
O = DB['objects']

RADIUS = 90         # yards: veins this close are one group
DETOUR = 600        # yards: a lone vein costing more than this is left out
COVER = 75          # yards: a vein this close to the line needs no corner of its own

ROUTES = [
    dict(key='mine-hyjal', zone=616, title='Mining loop: Mount Hyjal (Thorium)',
         size=(3450, 2300), ores={566779: 'Heavy Thorium'},
         text='Follow the mining line round Mount Hyjal and mine the veins along it.',
         tip='Needs Mining 275 to mine here, 300 for Heavy Thorium (Rich Thorium grows here too). Heavy Thorium Ore is smelted only at a Molten '
             'Foundry. Careful in Mourning\'s Rest (the Fleshflayer Raveners\' disease slows you) and in the middle '
             'of Dae\'Gun (patrolling Doomguards).'),
    dict(key='mine-winterspring', zone=618, title='Mining loop: Winterspring (Thorium, Truesilver, Mithril)',
         size=(7100, 4733), ores={175404: 'Rich Thorium', 324: 'Small Thorium', 2047: 'Truesilver',
                                  2040: 'Mithril', 1734: 'Gold'},
         text='Follow the mining line round Winterspring and mine the veins along it.',
         tip='Small Thorium needs Mining 245, Rich Thorium 275. Veins in the caves and gorges count too: '
             'watch for the demons in Darkwhisper Gorge.'),
    dict(key='mine-epl', zone=139, title='Mining loop: Eastern Plaguelands (Thorium, Truesilver, Mithril)',
         size=(4031.25, 2687.5), ores={175404: 'Rich Thorium', 324: 'Small Thorium', 2047: 'Truesilver',
                                       2040: 'Mithril', 1734: 'Gold'},
         text='Follow the mining line round Eastern Plaguelands and mine the veins along it.',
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
        out.append(dict(p=(cx, cy), n=len(group), veins=group))
        left = [q for q in left if q not in group]
    return out


def loop_len(route, order):
    return sum(yd(route, order[i]['p'], order[(i + 1) % len(order)]['p']) for i in range(len(order)))


def two_opt(route, order):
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


def or_opt(route, order):
    """Move runs of 1-3 corners to a better place in the loop."""
    improved = True
    while improved:
        improved = False
        n = len(order)
        for k in (1, 2, 3):
            for i in range(n):
                run = [order[(i + m) % n] for m in range(k)]
                prev, nxt = order[i - 1], order[(i + k) % n]
                cut = yd(route, prev['p'], run[0]['p']) + yd(route, run[-1]['p'], nxt['p']) - yd(route, prev['p'], nxt['p'])
                rest = [w for w in order if not any(w is r for r in run)]
                best = None
                for j in range(len(rest)):
                    a, b = rest[j]['p'], rest[(j + 1) % len(rest)]['p']
                    for rr in (run, run[::-1]):
                        add = yd(route, a, rr[0]['p']) + yd(route, rr[-1]['p'], b) - yd(route, a, b)
                        if add < cut - 0.5 and (best is None or add < best[0]):
                            best = (add, j, rr)
                if best:
                    _, j, rr = best
                    order[:] = rest[:j + 1] + list(rr) + rest[j + 1:]
                    improved = True
                    break
            if improved: break
    return order


def tsp(route, wps):
    best = None
    for start in wps:
        order, left = [start], [w for w in wps if w is not start]
        while left:
            nxt = min(left, key=lambda w: yd(route, order[-1]['p'], w['p']))
            order.append(nxt)
            left.remove(nxt)
        two_opt(route, order)
        or_opt(route, order)
        two_opt(route, order)
        if best is None or loop_len(route, order) < loop_len(route, best) - 0.01:
            best = order
    # start where it is northernmost, so the file does not change for nothing
    i = min(range(len(best)), key=lambda k: (best[k]['p'][1], best[k]['p'][0]))
    return best[i:] + best[:i]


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


def seg_dist(route, p, a, b):
    w, h = route['size']
    px, py = p[0] * w / 100, p[1] * h / 100
    ax, ay, bx, by = a[0] * w / 100, a[1] * h / 100, b[0] * w / 100, b[1] * h / 100
    dx, dy = bx - ax, by - ay
    l2 = dx * dx + dy * dy
    t = 0 if l2 == 0 else max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / l2))
    return math.hypot(ax + dx * t - px, ay + dy * t - py)


def line_dist(route, p, order):
    return min(seg_dist(route, p, order[i]['p'], order[(i + 1) % len(order)]['p']) for i in range(len(order)))


def dists(route, veins, order):
    """Distance in yards from each vein to the closed line (numpy, all at once)."""
    w, h = route['size']
    V = np.array(veins, float) * [w / 100, h / 100]
    A = np.array([o['p'] for o in order], float) * [w / 100, h / 100]
    B = np.roll(A, -1, axis=0)
    D = B - A
    L2 = np.maximum((D ** 2).sum(1), 1e-9)
    T = np.clip(((V[:, None, :] - A[None]) * D[None]).sum(2) / L2[None], 0, 1)
    P = A[None] + T[..., None] * D[None]
    return np.sqrt(((P - V[:, None, :]) ** 2).sum(2)).min(1)


def simplify(route, order):
    """Take out corners the line can do without: no vein ends up further than
    COVER yards from the line (or than it was before, if that was further).
    Biggest saving first."""
    veins = [v for w in order for v in w['veins']]
    allow = np.maximum(dists(route, veins, order), COVER)
    while len(order) > 4:
        cands = []
        for i, w in enumerate(order):
            prev, nxt = order[i - 1]['p'], order[(i + 1) % len(order)]['p']
            save = yd(route, prev, w['p']) + yd(route, w['p'], nxt) - yd(route, prev, nxt)
            if save > 1: cands.append((save, i))
        done = False
        for save, i in sorted(cands, reverse=True):
            rest = order[:i] + order[i + 1:]
            if (dists(route, veins, rest) <= allow + 0.5).all():
                del order[i]
                done = True
                break
        if not done: break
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
        kept = [v for w in order for v in w['veins']]
        order = simplify(r, order)
        dd = dists(r, kept, order)
        near = int((dd <= COVER + 1).sum())
        length = loop_len(r, order)
        report.append('%s: %d veins, %d kept, line of %d corners, %.0f yd round, %d of the kept veins within %d yd of it (furthest %.0f)' % (
            r['key'], len(pts), len(kept), len(order), length, near, COVER, dd.max()))
        path = ', '.join('%.2f, %.2f' % w['p'] for w in order)
        out.append('TIP = %s' % lua(r['tip'] + ' Keep Find Minerals on: the line runs past the veins, your minimap shows them.'
                                    ' /wf farm off (or Automatic in the chapter picker) stops it.'))
        for faction, suffix in (('Alliance', 'A'), ('Horde', 'H')):
            out.append('WF:AddGuide({')
            out.append('    key = %s, faction = %s, pinOnly = true, loop = true, farm = %s,' % (
                lua('FARM-%s-%s' % (r['key'], suffix)), lua(faction), lua(r['key'])))
            out.append('    levels = { 1, 60 }, ord = { EK = 1000, K = 1000 },')
            out.append('    title = %s,' % lua(r['title']))
            out.append('    path = { %s },' % path)
            out.append('    steps = {')
            out.append('        { t = "farm", az = %d, x = %.2f, y = %.2f, text = %s, tip = TIP },' % (
                r['zone'], order[0]['p'][0], order[0]['p'][1], lua(r['text'])))
            out.append('    },')
            out.append('})')
            out.append('')
    path = os.path.join(sys.argv[1], 'Guides', 'Farm.lua')
    open(path, 'w').write('\n'.join(out) + '\n')
    print('wrote', path)
    for line in report: print(' ', line)


if __name__ == '__main__':
    main()
