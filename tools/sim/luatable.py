"""Read the tables in a WoW SavedVariables file into Python (dicts and lists)."""
import re

TOKEN = re.compile(r'\s*(?:(--[^\n]*)|("(?:[^"\\]|\\.)*")|(-?\d+\.?\d*(?:[eE][-+]?\d+)?)|(\w+)|(.))', re.S)


def parse(text):
    """{global name: value} for every top-level assignment."""
    toks = []
    for m in TOKEN.finditer(text):
        c, s, n, w, p = m.groups()
        if c: continue
        if s is not None: toks.append(('s', bytes(s[1:-1], 'utf-8').decode('unicode_escape').encode('latin-1', 'ignore').decode('utf-8', 'replace') if '\\' in s else s[1:-1]))
        elif n is not None: toks.append(('n', float(n) if ('.' in n or 'e' in n.lower()) else int(n)))
        elif w is not None: toks.append(('w', w))
        elif p and p.strip(): toks.append(('p', p))
    pos = 0

    def value():
        nonlocal pos
        k, v = toks[pos]
        if k in 'sn': pos += 1; return v
        if k == 'w':
            pos += 1
            return {'nil': None, 'true': True, 'false': False}.get(v, v)
        if (k, v) == ('p', '{'):
            pos += 1
            d, arr = {}, []
            while toks[pos] != ('p', '}'):
                if toks[pos] == ('p', '['):
                    pos += 1
                    key = value()
                    assert toks[pos] == ('p', ']'); pos += 1
                    assert toks[pos] == ('p', '='); pos += 1
                    d[key] = value()
                elif toks[pos][0] == 'w' and toks[pos + 1] == ('p', '='):
                    key = toks[pos][1]; pos += 2
                    d[key] = value()
                else:
                    arr.append(value())
                if toks[pos] in (('p', ','), ('p', ';')): pos += 1
            pos += 1
            if arr and not d: return arr
            for i, a in enumerate(arr): d[i + 1] = a
            return d
        raise ValueError('unexpected %r at %d' % (toks[pos], pos))

    out = {}
    while pos < len(toks):
        if toks[pos][0] == 'w' and pos + 1 < len(toks) and toks[pos + 1] == ('p', '='):
            name = toks[pos][1]; pos += 2
            out[name] = value()
        else:
            pos += 1
    return out
