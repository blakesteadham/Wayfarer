"""Static reader for the QuestieDB Forever data. It only *reads* the Lua
files as text and parses table literals; it never executes any of them."""
import re, json, sys, os

ROOT = sys.argv[1]
OUT = sys.argv[2]

RACE = dict(HUMAN=1, ORC=2, DWARF=4, NIGHT_ELF=8, UNDEAD=16, TAUREN=32, GNOME=64, TROLL=128,
            SKYBORNE_ALLIANCE=2**32, SKYBORNE_HORDE=2**33, NONE=0)
RACE['ALL_ALLIANCE'] = 1 + 4 + 8 + 64 + 2**32
RACE['ALL_HORDE'] = 2 + 16 + 32 + 128 + 2**33
CLASS = dict(WARRIOR=1, PALADIN=2, HUNTER=4, ROGUE=8, PRIEST=16, SHAMAN=64, MAGE=128, WARLOCK=256, DRUID=1024, NONE=0)

def read(p):
    with open(os.path.join(ROOT, p), encoding='utf-8', errors='replace') as f:
        return f.read()

ZONES = {}
for m in re.finditer(r'^\s*([A-Z][A-Z0-9_]*)\s*=\s*(-?\d+)\s*,', read('src/corrections/enum/zones.lua'), re.M):
    ZONES.setdefault(m.group(1), int(m.group(2)))

TOKEN = re.compile(r'''
    (?P<ws>\s+|--\[\[.*?\]\]|--[^\n]*)
  | (?P<num>0x[0-9a-fA-F]+|\d+\.?\d*(?:[eE][-+]?\d+)?|\.\d+)
  | (?P<str>"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')
  | (?P<lstr>\[\[.*?\]\])
  | (?P<name>[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*)
  | (?P<op>\.\.|[{}\[\]=,;()+\-*/:#<>~])
''', re.S | re.X)

def enum(path, var):
    t = read(path)
    m = re.search(re.escape(var) + r'\s*=\s*\{(.*?)\n\}', t, re.S)
    return {a: int(b) for a, b in re.findall(r'^\s*([A-Z][A-Z0-9_]*)\s*=\s*(-?\d+)\s*,', m.group(1), re.M)}
SORT = enum('src/corrections/enum/quests.lua', 'constants.sortKeys')
RANK = dict(NORMAL=0, ELITE=1, RARE_ELITE=2, BOSS=3, RARE=4)
SPECIAL = dict(NONE=0, REPEATABLE=1)

class Sym(str):
    pass

def resolve(name):
    if name == 'nil': return None
    if name == 'true': return True
    if name == 'false': return False
    head, _, tail = name.partition('.')
    if head in ('zoneIDs',) and tail in ZONES: return ZONES[tail]
    if head in ('raceIDs', 'raceKeys') and tail in RACE: return RACE[tail]
    if head in ('classIDs', 'classKeys') and tail in CLASS: return CLASS[tail]
    if head == 'sortKeys' and tail in SORT: return SORT[tail]
    if head == 'npcRanks' and tail in RANK: return RANK[tail]
    if head == 'specialFlags' and tail in SPECIAL: return SPECIAL[tail]
    return Sym(name)

def unq(s):
    body = s[1:-1]
    return re.sub(r'\\(.)', lambda m: {'n': '\n', 't': '\t'}.get(m.group(1), m.group(1)), body)

class P:
    def __init__(self, text, pos):
        self.t, self.i = text, pos
    def peek(self):
        while True:
            m = TOKEN.match(self.t, self.i)
            if not m: return None, None, self.i
            if m.lastgroup == 'ws':
                self.i = m.end(); continue
            return m.lastgroup, m.group(), m.end()
    def take(self):
        k, v, e = self.peek()
        self.i = e
        return k, v
    def expect(self, op):
        k, v = self.take()
        if v != op: raise ValueError('expected %r got %r at %d' % (op, v, self.i))
    def value(self):
        v = self.atom()
        while True:
            k, op, e = self.peek()
            if k == 'op' and op in '+-*':
                self.i = e
                r = self.atom()
                if isinstance(v, (int, float)) and isinstance(r, (int, float)) and not isinstance(v, bool):
                    v = v + r if op == '+' else v - r if op == '-' else v * r
                else:
                    v = Sym('%s%s%s' % (v, op, r))
            else:
                return v
    def atom(self):
        k, v = self.take()
        if k == 'num':
            return int(v, 16) if v.startswith('0x') else (float(v) if ('.' in v or 'e' in v.lower()) else int(v))
        if k == 'str': return unq(v)
        if k == 'lstr': return v[2:-2]
        if k == 'name':
            if v == 'function': raise ValueError('function')
            nk, nv, ne = self.peek()
            if nv in ('(', ':'): raise ValueError('call')
            return resolve(v)
        if v == '-':
            r = self.atom()
            if isinstance(r, (int, float)): return -r
            raise ValueError('neg')
        if v == '{': return self.table()
        if v == '(':
            r = self.value(); self.expect(')'); return r
        raise ValueError('unexpected %r at %d' % (v, self.i))
    def skip_field(self):
        depth = 0
        while True:
            k, v, e = self.peek()
            if k is None: raise ValueError('eof')
            if k == 'op':
                if v in '{([': depth += 1
                elif v in '})]':
                    if depth == 0 and v == '}': return
                    depth -= 1
                elif v in ',;' and depth == 0: return
            elif k == 'name' and v in ('function', 'do', 'if'):
                depth += 1
            elif k == 'name' and v == 'end':
                depth -= 1
            self.i = e
    def table(self):
        arr, d, n = {}, {}, 0
        while True:
            k, v, e = self.peek()
            if v == '}':
                self.i = e; break
            start = self.i
            try:
                if v == '[':
                    self.i = e
                    key = self.value(); self.expect(']'); self.expect('=')
                    val = self.value()
                    d[key] = val
                elif k == 'name':
                    # name = value ?  or positional identifier
                    save = self.i
                    self.i = e
                    k2, v2, e2 = self.peek()
                    if v2 == '=':
                        self.i = e2
                        d[v] = self.value()
                    else:
                        self.i = save
                        n += 1; arr[n] = self.value()
                else:
                    n += 1; arr[n] = self.value()
            except ValueError:
                self.i = start
                self.skip_field()
            k, v, e = self.peek()
            if v in (',', ';'): self.i = e
        if d or any(i not in arr for i in range(1, n + 1)):
            out = dict(arr); out.update(d); return out
        return [arr[i] for i in range(1, n + 1)]

def keys_from(text, varname):
    m = re.search(r'%s\s*=\s*\{(.*?)\n\}' % re.escape(varname), text, re.S)
    out = {}
    for km in re.finditer(r"^\s*\['(\w+)'\]\s*=\s*(\d+)", m.group(1), re.M):
        out[int(km.group(2))] = km.group(1)
    return out

def base(path, keysvar, datavar):
    text = read(path)
    keys = keys_from(text, keysvar)
    start = text.index(datavar + ' = [[return {') + len(datavar + ' = [[return ')
    table = P(text, start + 1).table()
    out = {}
    for id_, row in table.items():
        rec = {}
        items = row.items() if isinstance(row, dict) else enumerate(row, 1)
        for i, v in items:
            if isinstance(i, int) and i in keys and v is not None: rec[keys[i]] = v
        out[id_] = rec
    return out, keys

def corrections(path, prefix):
    text = read(path)
    m = re.search(r':Load\(\).*?\n\s*return\s*\{', text, re.S)
    if not m: return {}
    table = P(text, m.end()).table()
    out = {}
    if not isinstance(table, dict): return out
    for id_, row in table.items():
        if not isinstance(id_, int) or not isinstance(row, dict): continue
        rec = {}
        for k, v in row.items():
            if isinstance(k, str) and k.startswith(prefix + '.'):
                rec[k[len(prefix) + 1:]] = v
        out[id_] = rec
    return out

def structured(v):
    return isinstance(v, list) and any(isinstance(e, (list, dict)) or e is None for e in v)

def add(old, new):
    if old is None: return new
    if new is None: return old
    if isinstance(old, dict) or isinstance(new, dict):
        o = dict(old) if isinstance(old, dict) else {i + 1: e for i, e in enumerate(old)}
        n = new if isinstance(new, dict) else {i + 1: e for i, e in enumerate(new)}
        for k, v in n.items(): o[k] = add(o.get(k), v)
        return o
    if isinstance(old, list) and isinstance(new, list):
        if structured(old) or structured(new):
            # positional (npcs, objects, items): add slot by slot
            if all(isinstance(e, list) and e and not structured(e) and len(e) == 2 and all(isinstance(c, float) for c in e) for e in old + new):
                return old + [e for e in new if e not in old]  # coordinate lists
            out = []
            for i in range(max(len(old), len(new))):
                out.append(add(old[i] if i < len(old) else None, new[i] if i < len(new) else None))
            return out
        return old + [e for e in new if e not in old]
    return new

def remove(old, gone):
    if old is None or gone is None: return old
    if isinstance(old, list) and isinstance(gone, list):
        if structured(old) or structured(gone):
            return [remove(o, gone[i] if i < len(gone) else None) for i, o in enumerate(old)]
        return [e for e in old if e not in gone]
    return old

def merge(db, fix):
    for id_, rec in fix.items():
        cur = db.setdefault(id_, {})
        for k, v in rec.items():
            if k.endswith('_add'):
                cur[k[:-4]] = add(cur.get(k[:-4]), v)
            elif k.endswith('_remove'):
                cur[k[:-7]] = remove(cur.get(k[:-7]), v)
            else:
                cur[k] = v

stats = {}
quests, _ = base('data/Forever/foreverQuestDB.lua', 'QuestieDB.questKeys', 'QuestieDB.questData')
npcs, _ = base('data/Forever/foreverNpcDB.lua', 'QuestieDB.npcKeys', 'QuestieDB.npcData')
objects, _ = base('data/Forever/foreverObjectDB.lua', 'QuestieDB.objectKeys', 'QuestieDB.objectData')
items, _ = base('data/Forever/foreverItemDB.lua', 'QuestieDB.itemKeys', 'QuestieDB.itemData')
stats['base'] = (len(quests), len(npcs), len(objects), len(items))
F = 'src/corrections/Forever/'
for db, prefix, files in (
    # Same order as the library's own load list for Forever.
    (quests, 'questKeys', [F + 'legacy/classicQuestFixes.lua', F + 'generated/foreverBaseQuest.lua', F + 'traces/foreverQuestTraces.lua', F + 'traces/foreverQuestRelationTraces.lua', F + 'foreverQuestFixes.lua']),
    (npcs, 'npcKeys', [F + 'legacy/classicNPCFixes.lua', F + 'generated/foreverBaseNpc.lua', F + 'traces/foreverNpcTraces.lua', F + 'foreverNPCFixes.lua']),
    (objects, 'objectKeys', [F + 'legacy/classicObjectFixes.lua', F + 'generated/foreverBaseObject.lua', F + 'traces/foreverObjectTraces.lua', F + 'foreverObjectFixes.lua']),
    (items, 'itemKeys', [F + 'legacy/classicItemFixes.lua', F + 'generated/foreverBaseItem.lua', F + 'traces/foreverItemTraces.lua', F + 'foreverItemFixes.lua']),
):
    for f in files:
        fx = corrections(f, prefix)
        stats[f] = len(fx)
        merge(db, fx)

def rel(table, slot):
    n = 0
    for id_, rec in table.items():
        for field, qf in (('questStarts', 'startedBy'), ('questEnds', 'finishedBy')):
            for q in rec.get(field) or []:
                if not isinstance(q, int) or q not in quests: continue
                cur = quests[q].get(qf)
                have = []
                def walk(v):
                    if isinstance(v, list):
                        for e in v: walk(e)
                    elif isinstance(v, dict):
                        for e in v.values(): walk(e)
                    elif isinstance(v, int): have.append(v)
                part = None
                if isinstance(cur, list) and len(cur) > slot: part = cur[slot]
                elif isinstance(cur, dict): part = cur.get(slot + 1)
                walk(part)
                if id_ not in have:
                    new = [None, None]; new[slot] = [id_]
                    quests[q][qf] = add(cur, new); n += 1
    return n
stats['relations from npcs'] = rel(npcs, 0)
stats['relations from objects'] = rel(objects, 1)

def clean(o):
    if isinstance(o, dict): return {str(k): clean(v) for k, v in o.items()}
    if isinstance(o, list): return [clean(v) for v in o]
    return o

json.dump({'quests': clean(quests), 'npcs': clean(npcs), 'objects': clean(objects), 'items': {k: {f: v[f] for f in ('name','npcDrops','objectDrops','itemDrops','vendors') if f in v} for k, v in clean(items).items()},
           'zones': {str(v): k for k, v in ZONES.items()}}, open(OUT, 'w'))
print(json.dumps(stats, indent=1))
print('final', len(quests), len(npcs), len(objects))
