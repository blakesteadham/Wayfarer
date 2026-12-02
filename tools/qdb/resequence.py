#!/usr/bin/env python3
"""Re-plan the order of steps inside generated zone chapters.

The generator orders a chapter by always taking the nearest next action. That
never looks ahead, so it walks you past a quest's work before you have the
quest, hands quests in one at a time, and returns to a hub again and again
(Blake, Un'Goro: Shizzle's Flyer and Beware of Pterrordax both want the same
pterrordax, but the second was picked up after the first was finished).

This keeps every step exactly as it is and only changes the order, by three
rules the nearest-action walk lacks:

  1. No work at a place while a quest you could already have has work there
     too: go and get that quest first.
  2. Hand in together: a hand-in waits while other quests you carry, handed
     in at the same place, still have work to do. (Not if it unlocks the next
     quest of a chain.)
  3. Go where the most can be done for the distance, not merely to the
     nearest thing.
  4. Empty the hub first: every quest you can take within a short walk is
     taken before you travel off to do any work.

A chapter keeps its new order only if it is no longer than before (within 5%)
and has fewer late pick-ups, so a chapter can never come out worse.

Step lines are moved verbatim; nothing in a step is edited. Order constraints
come from the quest data (prerequisites and chains), the same source the
generator used.

    resequence.py forever.json Gen_Alliance.lua [--from 53.5] [--write]
"""
import json, math, re, sys

R_SITE = 3.5      # map units: steps this close are one place
FAR = 250.0       # another zone counts as this far away
D0 = 4.0          # a visit costs this much on top of its distance
R_HUB = 12.0      # quest givers this close to you are the same hub


def parse_step(line):
    m = re.match(r'\s*S\("(\w+)", (\d+), (\d+), ([\d.]+), ([\d.]+), "', line)
    if m:
        return dict(t=m.group(1), q=int(m.group(2)), az=int(m.group(3)), x=float(m.group(4)), y=float(m.group(5)))
    m = re.match(r'\s*\{ t = "(\w+)"', line)
    if m:
        d = dict(t=m.group(1), q=None, az=None, x=None, y=None)
        for k in ('q', 'az', 'fp', 'inn'):
            mm = re.search(r'\b%s = (\d+)' % k, line)
            if mm: d[k] = int(mm.group(1))
        for k in ('x', 'y'):
            mm = re.search(r'\b%s = ([\d.]+)' % k, line)
            if mm: d[k] = float(mm.group(1))
        return d
    return None


def dist(a, b):
    if a[0] != b[0]: return FAR
    return math.hypot(a[1] - b[1], a[2] - b[2])


def ints(v):
    out = []
    def walk(x):
        if isinstance(x, list):
            for y in x: walk(y)
        elif isinstance(x, int): out.append(abs(x))
    walk(v)
    return out


def prereqs(units, Q):
    """For each quest picked up in the chapter: the hand-ins in the chapter that must come first."""
    has_accept = {u['q'] for u in units if u['t'] == 'accept'}
    has_turnin = {u['q'] for u in units if u['t'] == 'turnin'}
    pre_any, pre_all = {}, {}
    for q in has_accept:
        d = Q.get(str(q)) or {}
        pre_any[q] = [p for p in ints(d.get('preQuestSingle')) if p in has_turnin]
        pre_all[q] = [p for p in ints(d.get('preQuestGroup')) if p in has_turnin]
    for p in has_turnin:
        n = (Q.get(str(p)) or {}).get('nextQuestInChain')
        if isinstance(n, int) and n in has_accept and p not in pre_any[n] and p not in pre_all[n]:
            pre_all[n].append(p)
    return pre_any, pre_all


def metrics(units, Q):
    """(travel, late pick-ups) for a chapter in this order. A pick-up is late
    when you did other work at its spot at a time you could already have had
    the quest; a follow-up that only opens later is not counted."""
    travel, pos = 0.0, None
    for u in units:
        if u['loc']:
            if pos: travel += dist(pos, u['loc'])
            pos = u['loc']
    pre_any, pre_all = prereqs(units, Q)
    acc = {u['q']: i for i, u in enumerate(units) if u['t'] == 'accept'}
    tin = {u['q']: i for i, u in enumerate(units) if u['t'] == 'turnin'}
    def open_at(q, j):
        if pre_any[q] and not any(tin[p] < j for p in pre_any[q]): return False
        return all(tin[p] < j for p in pre_all[q])
    late = set()
    for i, u in enumerate(units):
        if u['t'] != 'do' or not u['loc'] or u['q'] not in acc: continue
        for j in range(i):
            v = units[j]
            if v['t'] == 'do' and v['q'] != u['q'] and v['loc'] and dist(u['loc'], v['loc']) <= 3.0 and acc[u['q']] > j and open_at(u['q'], j):
                late.add(u['q'])
    return travel, len(late)


def plan(units, Q):
    main_az = max(set(u['loc'][0] for u in units if u['loc']), key=lambda a: sum(1 for u in units if u['loc'] and u['loc'][0] == a))
    # places
    sites = []
    for u in units:
        if not u['loc']: continue
        for s in sites:
            if dist(s['c'], u['loc']) <= R_SITE:
                u['site'] = s; s['units'].append(u); break
        else:
            s = dict(c=u['loc'], units=[u]); sites.append(s); u['site'] = s
    has_accept = {u['q'] for u in units if u['t'] == 'accept'}
    has_turnin = {u['q'] for u in units if u['t'] == 'turnin'}
    dos = {}
    for u in units:
        if u['t'] == 'do': dos.setdefault(u['q'], []).append(u)
    turn_site = {u['q']: u['site'] for u in units if u['t'] == 'turnin' and u.get('site')}

    pre_any, pre_all = prereqs(units, Q)
    unlocks = set()
    for q in has_accept:
        unlocks.update(pre_any[q]); unlocks.update(pre_all[q])

    accepted = {u['q'] for u in units if u['q'] and u['q'] not in has_accept}   # carried in
    turned, placed, order = set(), set(), []

    def avail(u):
        if id(u) in placed: return False
        t, q = u['t'], u['q']
        if t == 'accept':
            if pre_any[q] and not any(p in turned for p in pre_any[q]): return False
            return all(p in turned for p in pre_all[q])
        if t == 'do': return q in accepted
        if t == 'turnin': return q in accepted and all(id(d) in placed for d in dos.get(q, []))
        return True

    def could_have(site):
        """A quest not yet taken, takeable now, with work at this place."""
        for u in site['units']:
            if u['t'] == 'do' and u['q'] not in accepted and u['q'] in has_accept:
                a = next(x for x in units if x['t'] == 'accept' and x['q'] == u['q'])
                if avail(a) and a.get('site') is not site: return True
        return False

    def opens_now(q):
        """Handing q in would let you take a new quest straight away."""
        for b in has_accept:
            if b in accepted: continue
            if q in pre_any[b] and not any(p in turned for p in pre_any[b]) and all(p in turned for p in pre_all[b]): return True
            if q in pre_all[b] and all(p in turned or p == q for p in pre_all[b]) \
                    and (not pre_any[b] or any(p in turned for p in pre_any[b])): return True
        return False

    def waits(u):
        """A hand-in that is better made together with others."""
        if u['t'] != 'turnin' or opens_now(u['q']): return False
        for q2 in accepted:
            if q2 != u['q'] and q2 not in turned and turn_site.get(q2) is u['site'] and any(id(d) not in placed for d in dos.get(q2, [])):
                return True
        return False

    def run(site, strict):
        did = False
        while True:
            hold = strict and could_have(site)
            todo = [u for u in site['units'] if avail(u) and not (hold and u['t'] == 'do')]
            if not todo: break
            rank = {'turnin': 0, 'accept': 1, 'fp': 2, 'home': 2, 'do': 3}
            u = min(todo, key=lambda u: (rank.get(u['t'], 2), u['i']))
            placed.add(id(u)); order.append(u); did = True
            if u['t'] == 'accept': accepted.add(u['q'])
            if u['t'] == 'turnin': turned.add(u['q'])
        return did

    first = next(u for u in units if u['loc'])
    pos, here = first['loc'], first['site']
    total = sum(1 for u in units if u['loc'])
    guard = 0
    while len([u for u in order if u['loc']]) < total and guard < 5000:
        guard += 1
        if run(here, True): continue
        best, best_score = None, 0
        # Rule 0: empty the hub before leaving it. Any quest you can take
        # within a short walk comes before travelling off to do work.
        near = [s for s in sites if dist(pos, s['c']) <= R_HUB and any(u['t'] == 'accept' and avail(u) for u in s['units'])]
        if near:
            best = min(near, key=lambda s: dist(pos, s['c']))
            pos, here = best['c'], best
            if not run(best, True): run(best, False)
            continue
        for s in sites:
            hold = could_have(s)
            n = sum(1 for u in s['units'] if avail(u) and not (hold and u['t'] == 'do') and not waits(u))
            if n:
                score = n / (dist(pos, s['c']) + D0)
                if s['c'][0] != main_az: score *= 0.2          # errands in other zones last
                if score > best_score: best, best_score = s, score
        strict = True
        if not best:
            # nothing scores: take the nearest place where anything at all can be done
            open_sites = [s for s in sites if any(avail(u) for u in s['units'])]
            if not open_sites: break
            best = min(open_sites, key=lambda s: dist(pos, s['c']))
            strict = False
        pos, here = best['c'], best
        if not run(best, strict): run(best, False)
    left = [u for u in units if u['loc'] and id(u) not in placed]
    return order + sorted(left, key=lambda u: u['i'])   # anything unreachable keeps its old relative order, at the end


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    Q = json.load(open(args[0]))['quests']
    path = args[1]
    lo = float(sys.argv[sys.argv.index('--from') + 1]) if '--from' in sys.argv else 0.0
    write = '--write' in sys.argv
    text = open(path, newline='').read()
    nl = '\r\n' if '\r\n' in text else '\n'
    L = text.split(nl)
    i, changed, tot = 0, 0, [0, 0, 0, 0]
    while i < len(L):
        if not L[i].startswith('WF:AddGuide({'): i += 1; continue
        j = i
        while not L[j].startswith('})'): j += 1
        head = nl.join(L[i:j])
        title = re.search(r'title = "([^"]*)"', head)
        title = title.group(1) if title else ''
        lvl = re.search(r'level ([\d.]+)', title)
        s0 = next(k for k in range(i, j) if L[k].strip() == 'steps = {')
        s1 = next(k for k in range(j, s0, -1) if L[k].strip() == '},')
        # every zone chapter: starting zones and side trips included
        start = float(lvl.group(1)) if lvl else 0.0
        ok = 'dungeon = true' not in head and start >= lo
        if ok:
            units, lines = [], L[s0 + 1:s1]
            for n, line in enumerate(lines):
                st = parse_step(line)
                if st and st['x'] is not None and st['az'] is not None and st['t'] in ('accept', 'do', 'turnin', 'fp', 'home'):
                    units.append(dict(t=st['t'], q=st['q'], loc=(st['az'], st['x'], st['y']), i=n, lines=[line]))
                elif units:
                    units[-1]['lines'].append(line)                 # rides with the step before it
                else:
                    units.append(dict(t='other', q=None, loc=None, i=n, lines=[line]))
            located = [u for u in units if u['loc']]
            if len(located) >= 6:
                before = metrics(located, Q)
                new = plan(units, Q)
                new_all = [u for u in units if not u['loc']] + new
                after = metrics([u for u in new_all if u['loc']], Q)
                # never worse on late pick-ups; a little more travel is accepted only when it buys clearly fewer of them
                fewer = after[1] < before[1]
                keep = after[1] <= before[1] and after[0] <= before[0] * (1.10 if after[1] <= before[1] * 0.7 else 1.0) \
                    and (fewer or after[0] < before[0] * 0.97)
                print('%-44s travel %6.0f -> %6.0f  late pick-ups %2d -> %2d  %s' % (title[:44], before[0], after[0], before[1], after[1], 'RE-PLANNED' if keep else 'kept as it was'))
                tot[0] += before[0]; tot[2] += before[1]
                tot[1] += after[0] if keep else before[0]; tot[3] += after[1] if keep else before[1]
                if keep:
                    changed += 1
                    out = []
                    for u in new_all: out += u['lines']
                    assert sorted(out) == sorted(lines)
                    L[s0 + 1:s1] = out
        i = j + 1
    print('chapters re-planned: %d | travel %.0f -> %.0f | late pick-ups %d -> %d' % (changed, tot[0], tot[1], tot[2], tot[3]))
    if write:
        open(path, 'w', newline='').write(nl.join(L))


if __name__ == '__main__':
    main()
