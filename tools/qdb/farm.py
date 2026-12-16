#!/usr/bin/env python3
"""Writes Guides/Farm.lua: looping gathering routes (mining for now).

Each route is one continuous closed line round a zone, the way Zygor's
gathering routes work: a pin-only chapter (loop = true) with a single "farm"
step and the line in `path`. The engine draws the whole line on the world
map and the minimap, and the arrow aims a little way ahead of where you are
on it, so you just follow the line and mine what your minimap shows.

The line keeps to walkable ground. The game gives no terrain to an addon or
to us, so walkable ground is worked out from evidence:
  * where Blake has actually walked (Wayfarer's learned paths from his PC,
    tools/qdb/walked.txt; Mount Hyjal and Winterspring),
  * mob patrol paths (QuestieDB Forever waypoints), drawn as lines,
  * every mob, NPC and object spawn in the zone (QuestieDB Forever): ground
    within about 18 yd of one is taken as walkable, and the further from any
    the dearer it gets, so the line goes round empty stretches (mountains,
    cliffs, deep water) instead of over them.
On a grid of 8-yard cells, each leg between two vein groups is the cheapest
path over that cost; the loop order uses those path costs, not straight
lines.

How a route is made:
  * Ore vein spawn points per zone: the QuestieDB Forever dataset (objects).
  * Veins within RADIUS yards are grouped; each group's corner is the vein
    nearest its middle (a real spot on the ground).
  * The corners are ordered into a closed loop by walking cost: nearest
    neighbour from every start, 2-opt, or-opt, 2-opt; the cheapest wins.
  * A corner with a single vein that costs a long detour is dropped.
  * Corners are taken out, biggest saving first, while every vein stays
    within COVER yards of the walking line (or as close as it already was).
  * The legs are joined and straightened where a straight stretch stays on
    ground as good as the path it replaces.
Zone sizes in yards: Winterspring and Eastern Plaguelands from the Classic
map data; Mount Hyjal from Blake's two Hyjal flight paths (Bluebell and
Fayran Elthas: their map spots and the world positions his flight map gave).

Notes in the tips come from: Method's Forever mining routes guide (Mount
Hyjal: 275 skill, 300 for Heavy Thorium; Mourning's Rest disease mobs; the
demons in the middle of Dae'Gun), the Warcraft Wiki Forever mining page
(Small Thorium 245, Rich Thorium 275, Heavy Thorium 300).

    python3 farm.py ADDON_DIR [--plot out.png]
"""
import json, math, os, sys
import numpy as np
from scipy import ndimage
from skimage.graph import MCP_Geometric

HERE = os.path.dirname(os.path.abspath(__file__))
DB = json.load(open(os.environ.get('WF_DATA', '/home/claude/data/forever.json')))
O, N = DB['objects'], DB['npcs']

CELL = 8            # yards per grid cell
RADIUS = 90         # yards: veins this close are one group
DETOUR = 900        # walking cost: a lone vein costing more than this is left out
COVER = 75          # yards: a vein this close to the line needs no corner of its own
NEAR = 18           # yards from a spawn that count as walkable
REACH = 160         # yards from the zone's spawns beyond which ground is taken as not the zone's
OUTSIDE = 120       # cost per yard outside that (only used if nothing else connects)

ROUTES = [
    dict(key='mine-hyjal', zone=616, title='Mining loop: Mount Hyjal (Thorium)',
         size=(3431, 2476.5), ores={566779: 'Heavy Thorium'},
         text='Follow the mining line round Mount Hyjal and mine the veins along it.',
         tip='Needs Mining 275 to mine here, 300 for Heavy Thorium (Rich Thorium grows here too). Heavy Thorium Ore is smelted only at a Molten '
             'Foundry. Careful in Mourning\'s Rest (the Fleshflayer Raveners\' disease slows you) and in the middle '
             'of Dae\'Gun (patrolling Doomguards).'),
    dict(key='mine-winterspring', zone=618, title='Mining loop: Winterspring (Thorium, Truesilver, Mithril)',
         size=(7100, 4733.33), ores={175404: 'Rich Thorium', 324: 'Small Thorium', 2047: 'Truesilver',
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


# ---------------------------------------------------------------- data

def veins(route):
    pts = []
    for oid in route['ores']:
        for p in (O[str(oid)].get('spawns') or {}).get(str(route['zone']), []):
            if isinstance(p, list) and len(p) >= 2 and p[0] >= 0:
                pts.append((p[0], p[1]))
    uniq = []
    for p in pts:   # the same spot listed for several ores is one spot
        if not any(abs(p[0] - q[0]) < 0.3 and abs(p[1] - q[1]) < 0.3 for q in uniq):
            uniq.append(p)
    return uniq


def spawns(zone):
    """Every spawn in the zone (map percent) and the patrol paths."""
    z = str(zone)
    pts, trails = [], []
    for table in (N, O):
        for v in table.values():
            for p in (v.get('spawns') or {}).get(z, []) or []:
                if isinstance(p, list) and len(p) >= 2 and 0 <= p[0] <= 100 and 0 <= p[1] <= 100:
                    pts.append((p[0], p[1]))
            wp = v.get('waypoints')
            if isinstance(wp, dict):
                for path in wp.get(z) or []:
                    line = [tuple(p[:2]) for p in path if isinstance(p, list) and len(p) >= 2]
                    if len(line) > 1: trails.append(line)
    return pts, trails


def walked(zone):
    out = []
    path = os.path.join(HERE, 'walked.txt')
    if os.path.exists(path):
        for line in open(path):
            if line.startswith('#'): continue
            z, x, y = line.split()
            if int(z) == zone: out.append((float(x), float(y)))
    return out


# ---------------------------------------------------------------- grid

class Grid:
    def __init__(self, route):
        self.W, self.H = route['size']
        self.cols, self.rows = int(self.W / CELL) + 1, int(self.H / CELL) + 1

    def cell(self, p):
        c = min(self.cols - 1, max(0, int(p[0] / 100 * self.W / CELL)))
        r = min(self.rows - 1, max(0, int(p[1] / 100 * self.H / CELL)))
        return r, c

    def pct(self, rc):
        r, c = rc
        return ((c + 0.5) * CELL / self.W * 100, (r + 0.5) * CELL / self.H * 100)

    def yd(self, a, b):
        return math.hypot((a[0] - b[0]) * self.W / 100, (a[1] - b[1]) * self.H / 100)

    def line_cells(self, a, b):
        (r1, c1), (r2, c2) = self.cell(a), self.cell(b)
        n = max(abs(r2 - r1), abs(c2 - c1), 1)
        return [(round(r1 + (r2 - r1) * k / n), round(c1 + (c2 - c1) * k / n)) for k in range(n + 1)]


def cost_grid(route, g):
    pts, trails = spawns(route['zone'])
    seen = np.zeros((g.rows, g.cols), bool)
    for p in pts: seen[g.cell(p)] = True
    trail = np.zeros((g.rows, g.cols), bool)
    for line in trails:
        for a, b in zip(line, line[1:]):
            if g.yd(a, b) <= 80:
                for rc in g.line_cells(a, b): trail[rc] = True
    seen |= trail
    d = ndimage.distance_transform_edt(~seen) * CELL        # yards to the nearest spawn
    inside = d <= REACH
    walk = np.zeros((g.rows, g.cols), bool)
    for p in walked(route['zone']): walk[g.cell(p)] = True
    walk = ndimage.binary_dilation(walk) & inside
    good = walk | trail
    cost = np.where(d <= NEAR, 1.8, 1.8 + ((d - NEAR) / 12.0) ** 2)
    cost = np.minimum(cost, 60.0)
    cost[good] = 1.0
    cost[~inside] = OUTSIDE
    return cost, dict(spawns=len(pts), trails=len(trails), walked=int(walk.sum()))


# ---------------------------------------------------------------- loop

def groups(g, pts):
    left, out = list(pts), []
    while left:
        best = max(left, key=lambda p: sum(1 for q in left if g.yd(p, q) <= RADIUS))
        grp = [q for q in left if g.yd(best, q) <= RADIUS]
        cx = sum(q[0] for q in grp) / len(grp)
        cy = sum(q[1] for q in grp) / len(grp)
        mid = min(grp, key=lambda q: g.yd(q, (cx, cy)))
        out.append(dict(p=mid, veins=grp))
        left = [q for q in left if q not in grp]
    return out


class Paths:
    """Cheapest walking paths between corners over the cost grid."""
    def __init__(self, g, cost, corners):
        self.g, self.cost, self.corners = g, cost, corners
        self.cells = [g.cell(c['p']) for c in corners]
        n = len(corners)
        D = np.zeros((n, n))
        self.cache = {}
        for i in range(n):
            m = MCP_Geometric(cost)
            acc, _ = m.find_costs([self.cells[i]])
            for j in range(n): D[i, j] = acc[self.cells[j]]
        self.D = (D + D.T) / 2

    def path(self, i, j):
        key = (min(i, j), max(i, j))
        if key not in self.cache:
            m = MCP_Geometric(self.cost)
            m.find_costs([self.cells[key[0]]], [self.cells[key[1]]])
            self.cache[key] = [tuple(rc) for rc in m.traceback(self.cells[key[1]])]
        p = self.cache[key]
        return p if i <= j else p[::-1]

    def loop_cells(self, order):
        out = []
        for k in range(len(order)):
            leg = self.path(order[k], order[(k + 1) % len(order)])
            out.extend(leg[:-1])
        return out


def loop_cost(D, order):
    return sum(D[order[k], order[(k + 1) % len(order)]] for k in range(len(order)))


def two_opt(D, order):
    improved = True
    while improved:
        improved = False
        n = len(order)
        for i in range(n - 1):
            for j in range(i + 2, n if i > 0 else n - 1):
                a, b, c, d = order[i], order[i + 1], order[j], order[(j + 1) % n]
                if D[a, c] + D[b, d] < D[a, b] + D[c, d] - 0.01:
                    order[i + 1:j + 1] = reversed(order[i + 1:j + 1])
                    improved = True
    return order


def or_opt(D, order):
    improved = True
    while improved:
        improved = False
        n = len(order)
        for k in (1, 2, 3):
            for i in range(n):
                run = [order[(i + m) % n] for m in range(k)]
                prev, nxt = order[i - 1], order[(i + k) % n]
                cut = D[prev, run[0]] + D[run[-1], nxt] - D[prev, nxt]
                rest = [w for w in order if w not in run]
                best = None
                for j in range(len(rest)):
                    a, b = rest[j], rest[(j + 1) % len(rest)]
                    for rr in (run, run[::-1]):
                        add = D[a, rr[0]] + D[rr[-1], b] - D[a, b]
                        if add < cut - 0.5 and (best is None or add < best[0]):
                            best = (add, j, rr)
                if best:
                    _, j, rr = best
                    order[:] = rest[:j + 1] + list(rr) + rest[j + 1:]
                    improved = True
                    break
            if improved: break
    return order


def tsp(D, idx):
    best = None
    for start in idx:
        order, left = [start], [i for i in idx if i != start]
        while left:
            nxt = min(left, key=lambda j: D[order[-1], j])
            order.append(nxt)
            left.remove(nxt)
        two_opt(D, order); or_opt(D, order); two_opt(D, order)
        if best is None or loop_cost(D, order) < loop_cost(D, best) - 0.01:
            best = order
    return best


def prune(D, corners, order):
    changed = True
    while changed and len(order) > 3:
        changed = False
        for k, i in enumerate(order):
            if len(corners[i]['veins']) > 1: continue
            prev, nxt = order[k - 1], order[(k + 1) % len(order)]
            if D[prev, i] + D[i, nxt] - D[prev, nxt] > DETOUR:
                del order[k]
                changed = True
                break
    return order


def vein_dists(g, vs, cells):
    P = np.array([g.pct(rc) for rc in cells]) * [g.W / 100, g.H / 100]
    V = np.array(vs) * [g.W / 100, g.H / 100]
    out = np.empty(len(V))
    for k in range(0, len(V), 64):
        out[k:k + 64] = np.sqrt(((V[k:k + 64, None, :] - P[None]) ** 2).sum(2)).min(1)
    return out


def thin(paths, order, vs):
    """Take out corners while every vein stays near the walking line."""
    g, D = paths.g, paths.D
    allow = np.maximum(vein_dists(g, vs, paths.loop_cells(order)), COVER)
    while len(order) > 4:
        cands = []
        for k, i in enumerate(order):
            prev, nxt = order[k - 1], order[(k + 1) % len(order)]
            save = D[prev, i] + D[i, nxt] - D[prev, nxt]
            if save > 1: cands.append((save, i))
        done = False
        for save, i in sorted(cands, reverse=True)[:12]:
            rest = [x for x in order if x != i]
            if (vein_dists(g, vs, paths.loop_cells(rest)) <= allow + 0.5).all():
                order[:] = rest
                done = True
                break
        if not done: break
    return order


def straighten(g, cost, cells):
    """Fewer points: a straight stretch replaces a run of path cells when it
    stays within 6 yards of them and crosses no ground worse than theirs."""
    pts = [g.pct(rc) for rc in cells]

    def ok(i, j):
        worst = max(cost[rc] for rc in cells[i:j + 1])
        for rc in g.line_cells(pts[i], pts[j]):
            if cost[rc] > worst + 0.01: return False
        ax, ay = pts[i][0] * g.W / 100, pts[i][1] * g.H / 100
        bx, by = pts[j][0] * g.W / 100, pts[j][1] * g.H / 100
        dx, dy = bx - ax, by - ay
        l2 = dx * dx + dy * dy or 1e-9
        for k in range(i + 1, j):
            px, py = pts[k][0] * g.W / 100, pts[k][1] * g.H / 100
            t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / l2))
            if math.hypot(ax + dx * t - px, ay + dy * t - py) > 6: return False
        return True

    out, i, n = [0], 0, len(pts)
    while i < n - 1:
        j = i + 1
        while j + 1 < n and j + 1 - i <= 150 and ok(i, j + 1): j += 1
        out.append(j)
        i = j
    return [pts[k] for k in out]


def lua(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


def build(r):
    g = Grid(r)
    cost, info = cost_grid(r, g)
    vs = veins(r)
    corners = groups(g, vs)
    paths = Paths(g, cost, corners)
    D = paths.D
    order = prune(D, corners, tsp(D, list(range(len(corners)))))
    kept = [v for i in order for v in corners[i]['veins']]
    order = thin(paths, order, kept)
    cells = paths.loop_cells(order)
    cells.append(cells[0])
    line = straighten(g, cost, cells)
    if len(line) > 1 and g.yd(line[0], line[-1]) < 1: line = line[:-1]
    dd = vein_dists(g, kept, cells)
    length = sum(g.yd(line[k], line[(k + 1) % len(line)]) for k in range(len(line)))
    rough = sum(1 for rc in cells if cost[rc] > 10)
    info.update(veins=len(vs), kept=len(kept), corners=len(order), points=len(line), length=length,
                near=int((dd <= COVER + 1).sum()), furthest=float(dd.max()), rough=rough * CELL)
    return dict(route=r, grid=g, cost=cost, line=line, veins=vs, info=info)


def main():
    out = ['-- Gathering loops, written by tools/qdb/farm.py. Do not edit by hand.',
           '-- Vein spawns from the QuestieDB Forever dataset; the line keeps to walkable ground',
           '-- (Blake\'s own walked paths, mob patrols and spawns). Only on when chosen (chapter picker or /wf farm).',
           'local _, WF = ...', 'local TIP', '']
    built = []
    for r in ROUTES:
        b = build(r)
        built.append(b)
        i = b['info']
        print('%s: %d veins (%d kept), %d corners, line of %d points, %.0f yd round; %d veins within %d yd (furthest %.0f); '
              '%d yd over ground with no sign of anyone walking it; evidence: %d spawns, %d patrols, %d walked cells' % (
                  r['key'], i['veins'], i['kept'], i['corners'], i['points'], i['length'], i['near'], COVER, i['furthest'],
                  i['rough'], i['spawns'], i['trails'], i['walked']), flush=True)
        path = ', '.join('%.2f, %.2f' % p for p in b['line'])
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
                r['zone'], b['line'][0][0], b['line'][0][1], lua(r['text'])))
            out.append('    },')
            out.append('})')
            out.append('')
    path = os.path.join(sys.argv[1], 'Guides', 'Farm.lua')
    open(path, 'w').write('\n'.join(out) + '\n')
    print('wrote', path)
    if '--plot' in sys.argv:
        import matplotlib
        matplotlib.use('Agg')
        import matplotlib.pyplot as plt
        fig, axs = plt.subplots(1, len(built), figsize=(9 * len(built), 8))
        for ax, b in zip(np.atleast_1d(axs), built):
            g, cost = b['grid'], b['cost']
            ax.imshow(np.log(cost), extent=(0, 100, 100, 0), cmap='Greys', aspect=g.H / g.W)
            v = np.array(b['veins'])
            ax.plot(v[:, 0], v[:, 1], 'o', color='#d80', ms=3)
            L = np.array(b['line'] + [b['line'][0]])
            ax.plot(L[:, 0], L[:, 1], '-', color='#06c', lw=1.6)
            ax.set_title(b['route']['key'])
        plt.tight_layout()
        plt.savefig(sys.argv[sys.argv.index('--plot') + 1], dpi=55)


if __name__ == '__main__':
    main()
