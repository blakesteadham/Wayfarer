"""Score the generated routes for flow, so a change that makes them worse
shows up as numbers.

  python3 -I review.py BUILD_DIR REPORTS_DIR

Reads gen_Alliance.json / gen_Horde.json written by route.py. Writes
metrics.json and review.md, and compares against baseline.json if present.
"""
import json, math, os, sys

BUILD, OUT = sys.argv[1], sys.argv[2]


def dist(a, b):
    return math.hypot((a[0] - b[0]) * 1.5, a[1] - b[1])


def chapter_metrics(ch):
    pts = [(s[2], s[3], s[4], s[0]) for s in ch['steps'] if s[0] != 'note' and len(s) > 4 and s[3] is not None]
    quests = len({s[1] for s in ch['steps'] if s[0] == 'accept'})
    hops, long_hops, zone_changes, backtracks = [], 0, 0, 0
    for i in range(1, len(pts)):
        a, b = pts[i - 1], pts[i]
        if a[0] != b[0]:
            zone_changes += 1
            continue
        d = dist(a[1:3], b[1:3])
        hops.append(d)
        if d > 30: long_hops += 1
    # A backtrack: coming back to a spot you already left, after going
    # somewhere else at least three stops away in between.
    for i in range(len(pts)):
        for j in range(i + 4, len(pts)):
            if pts[i][0] == pts[j][0] and dist(pts[i][1:3], pts[j][1:3]) < 4 \
                    and any(pts[k][0] != pts[i][0] or dist(pts[i][1:3], pts[k][1:3]) > 15 for k in range(i + 1, j)):
                backtracks += 1
                break
    return dict(steps=len(ch['steps']), quests=quests, travel=round(sum(hops), 1),
                travel_per_quest=round(sum(hops) / quests, 1) if quests else None,
                mean_hop=round(sum(hops) / len(hops), 1) if hops else 0, long_hops=long_hops,
                zone_changes=zone_changes, backtracks=backtracks,
                flight_paths=sum(1 for s in ch['steps'] if s[0] == 'fp'), inns=sum(1 for s in ch['steps'] if s[0] == 'home'))


metrics = {}
for side in ('Alliance', 'Horde'):
    path = os.path.join(BUILD, 'gen_%s.json' % side)
    if not os.path.exists(path): continue
    for ch in json.load(open(path)):
        metrics[ch['key']] = dict(title=ch['title'], side=side, **chapter_metrics(ch))

os.makedirs(OUT, exist_ok=True)
json.dump(metrics, open(os.path.join(OUT, 'metrics.json'), 'w'), indent=1, sort_keys=True)

zone = {k: m for k, m in metrics.items() if '-D-' not in k and m['quests']}
lines = ['# Route review', '']
for side in ('Alliance', 'Horde'):
    ms = [m for m in zone.values() if m['side'] == side]
    if not ms: continue
    q = sum(m['quests'] for m in ms)
    lines += ['## %s' % side, '',
              '- chapters: %d, quests: %d, steps: %d' % (len(ms), q, sum(m['steps'] for m in ms)),
              '- travel per quest (map units): %.1f' % (sum(m['travel'] for m in ms) / q),
              '- backtracks: %d, long hops: %d, trips to another zone: %d' % (
                  sum(m['backtracks'] for m in ms), sum(m['long_hops'] for m in ms), sum(m['zone_changes'] for m in ms)),
              '']
flags = []
for k, m in sorted(zone.items(), key=lambda kv: -(kv[1]['travel_per_quest'] or 0)):
    why = []
    if (m['travel_per_quest'] or 0) > 40: why.append('%.0f travel per quest' % m['travel_per_quest'])
    if m['quests'] >= 6 and m['backtracks'] > m['quests'] * 0.6: why.append('%d backtracks for %d quests' % (m['backtracks'], m['quests']))
    if m['quests'] < 4: why.append('only %d quests' % m['quests'])
    if m['zone_changes'] > 6: why.append('%d trips to another zone' % m['zone_changes'])
    if why: flags.append('- %s (%s): %s' % (m['title'], m['side'], '; '.join(why)))
lines += ['## Chapters to look at', ''] + (flags or ['- none']) + ['']

base_path = os.path.join(OUT, 'baseline.json')
if os.path.exists(base_path):
    base = json.load(open(base_path))
    changes = []
    for k, m in metrics.items():
        b = base.get(k)
        if not b:
            changes.append('- new chapter: %s (%s)' % (m['title'], m['side'])); continue
        for field in ('quests', 'travel_per_quest', 'backtracks'):
            old, new = b.get(field) or 0, m.get(field) or 0
            if old != new and abs(new - old) > max(2, 0.15 * abs(old)):
                changes.append('- %s (%s): %s %s -> %s' % (m['title'], m['side'], field.replace('_', ' '), old, new))
    for k, b in base.items():
        if k not in metrics: changes.append('- chapter gone: %s (%s)' % (b['title'], b['side']))
    lines += ['## Changed since the baseline', ''] + (changes or ['- nothing beyond normal noise']) + ['']
else:
    lines += ['## Changed since the baseline', '', '- no baseline yet (copy metrics.json to baseline.json to set one)', '']
open(os.path.join(OUT, 'review.md'), 'w').write('\n'.join(lines))
print('\n'.join(lines[:40]))
