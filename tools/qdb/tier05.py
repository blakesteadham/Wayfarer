#!/usr/bin/env python3
"""Writes Guides/Tier05.lua: the Dungeon Set 2 (Tier 0.5) quest chain, one
chapter per faction, for every class.

Sources, checked 2026-12-08:
  * warcrafttavern.com/forever/guides/dungeon-set-2-quests/ (WoW Forever):
    every step, its NPC, the class groups for the amulet bosses and their
    components, the shopping list, Honored with the Argent Dawn, ~220 gold.
  * destructoid.com (Forever): Tier 0.5 comes in a version per spec, Bind on
    Equip, chosen at each turn-in.
  * The QuestieDB Forever dataset: quest IDs (a classic ID and a Forever ID
    for each class version), NPC and mob positions.
  * QuestieDB support/Forever/Zones/dungeons.lua: dungeon entrances.

The chapter is not part of leveling: it is only on when chosen in the
chapter picker (pinOnly). Quests that come in a version per class carry the
IDs of every version (qs): whichever one you take is the one the route
follows. The pick-ups with a reward per spec are left to the player
(WF:AddChoose).

    python3 tier05.py ADDON_DIR
"""
import json, math, os, sys

DATA = os.environ.get('WF_DATA', '/home/claude/data/forever.json')
DB = json.load(open(DATA))
Q, N, O, I = DB['quests'], DB['npcs'], DB['objects'], DB['items']

CLASSES = ['WARRIOR', 'PALADIN', 'HUNTER', 'ROGUE', 'PRIEST', 'SHAMAN', 'MAGE', 'WARLOCK', 'DRUID']
SET = {'WARRIOR': 'Valor', 'PALADIN': 'Lightforge', 'HUNTER': 'Beaststalker', 'ROGUE': 'Shadowcraft',
       'PRIEST': 'Devout', 'SHAMAN': 'Elements', 'MAGE': 'Magister', 'WARLOCK': 'Dreadmist', 'DRUID': 'Wildheart'}

# Zones (area IDs, as the guides use them)
IF, ORG, TAN, BS, SIL, WS, EPL, FER, DW, HB, WPL = 1537, 1637, 440, 46, 1377, 618, 139, 357, 15, 267, 28
ZNAME = {IF: 'Ironforge', ORG: 'Orgrimmar', TAN: 'Tanaris', BS: 'Burning Steppes', SIL: 'Silithus', WS: 'Winterspring',
         EPL: 'Eastern Plaguelands', FER: 'Feralas', DW: 'Dustwallow Marsh', HB: 'Hillsbrad Foothills',
         WPL: 'Western Plaguelands'}

# Dungeon entrances (QuestieDB support/Forever/Zones/dungeons.lua)
BRM = (BS, 29.4, 38.3, 'Blackrock Mountain')      # from the Burning Steppes side
STRAT = (EPL, 26.52, 10.36, 'Stratholme')         # main gate
DMW = (FER, 60.3, 30.2, 'Dire Maul')
DME = (FER, 64.8, 30.2, 'Dire Maul')
DMN = (FER, 62.5, 24.9, 'Dire Maul')
SCHOLO = (WPL, 69.7, 73.2, 'Scholomance')


def spawns(rec):
    out = {}
    for z, pts in ((rec or {}).get('spawns') or {}).items():
        if not str(z).lstrip('-').isdigit(): continue
        good = [p for p in (pts or []) if isinstance(p, list) and len(p) >= 2 and p[0] >= 0]
        if good: out[int(z)] = good
    return out


def dense(pts, r=5.0):
    best, score = pts[0], -1
    for p in pts:
        near = [q for q in pts if math.hypot(p[0] - q[0], p[1] - q[1]) <= r]
        if len(near) > score:
            score = len(near)
            best = (sum(q[0] for q in near) / len(near), sum(q[1] for q in near) / len(near))
    return round(best[0], 2), round(best[1], 2)


def mobs(ids, zone, objects=False):
    pts = []
    for i in ids:
        pts += spawns((O if objects else N).get(str(i))).get(zone, [])
    if not pts: raise SystemExit('no spawns for %s in %s' % (ids, zone))
    return dense(pts)


def npc(i, zone):
    sp = spawns(N.get(str(i)))
    if zone not in sp: raise SystemExit('npc %s not in %s' % (i, zone))
    return tuple(round(v, 2) for v in sp[zone][0][:2])


def items_of(q):
    ob = Q[str(q)].get('objectives') or []
    it = ob[2] if len(ob) > 2 and ob[2] else []
    return [I.get(str(x[0]), {}).get('name') for x in it]


def versions(name, side, by='startedBy'):
    """{class: [ids]} for a quest that has a version per class: classic IDs first."""
    giver = 'Deliana' if side == 'Alliance' else 'Mokvar'
    out = {c: [] for c in CLASSES}
    for k, q in sorted(Q.items(), key=lambda kv: int(kv[0])):
        if q.get('name') != name: continue
        who = [N.get(str(n), {}).get('name') for grp in (q.get(by) or []) for n in (grp or [])]
        if not who:
            # (Some Forever versions have no NPC in the data; the text names them.)
            who = [g for g in ('Deliana', 'Mokvar') if g in ' '.join(q.get('objectivesText') or [])]
        if giver not in who: continue
        names = ' '.join(n or '' for n in items_of(k))
        hit = [c for c in CLASSES if SET[c] in names]
        if len(hit) != 1: raise SystemExit('%s %s: cannot tell the class (%s)' % (name, k, names))
        out[hit[0]].append(int(k))
    return out


# --- what a step looks like ------------------------------------------------
def step(t, q=None, at=None, text=None, **kw):
    s = dict(t=t, q=q, text=text)
    if at:
        s['az'], s['x'], s['y'] = at[0], at[1], at[2]
        if len(at) > 3: s['indoors'] = at[3]
    s.update({k: v for k, v in kw.items() if v is not None})
    return s


def where(az, text):
    return 'In %s: %s%s' % (ZNAME[az], text[0].lower(), text[1:])


def per_class(name, side, t, text_for, at, by='startedBy', **kw):
    """A step for a quest with a version per class."""
    vs = versions(name, side, by)
    over = {}
    for c in CLASSES:
        ids = vs[c]
        if not ids:
            # The data has no version of it for this class on this side (a
            # class new to the faction in Forever): found in the log by title.
            over[c] = {'name': name}
            if text_for: over[c]['text'] = text_for(c, None)
            continue
        over[c] = {'q': ids[0], 'qs': ids}
        if text_for:
            over[c]['text'] = text_for(c, ids[0])
    s = step(t, None, at, text_for(CLASSES[0], vs[CLASSES[0]][0]) if text_for else None, **kw)
    s['byClass'] = over
    return s, [i for ids in vs.values() for i in ids]


def plan(side):
    A_ = side == 'Alliance'
    home = IF if A_ else ORG
    giver_id, giver = (16013, 'Deliana') if A_ else (16012, 'Mokvar')
    G = (home,) + npc(giver_id, home)
    city = 'Ironforge' if A_ else 'Orgrimmar'
    ah = (IF, 24.16, 74.67) if A_ else (ORG, 55.84, 64.81)
    MUX = (TAN,) + npc(16014, TAN)
    ANTH = (EPL,) + npc(16016, EPL)
    choose = []
    S = []

    def talk(t, q, at, who, tip=None, **kw):
        txt = ('Talk to ' + who) if at[0] == home else where(at[0], 'Talk to ' + who)
        S.append(step(t, q, at, txt, tip=tip, **kw))

    # --- Part 1: the bracers ---------------------------------------------
    s, ids = per_class('An Earnest Proposition', side, 'accept', None, G,
                       tip='The Tier 0.5 chain. You need level 58, Honored with the Argent Dawn, about 220 gold over the '
                           'whole chain, and your Dungeon Set 1 pieces (each part takes some of them). Many steps are '
                           'dungeons or summoned bosses: bring a group. The pieces come in a version per spec: '
                           'read the rewards and accept the one you want yourself.')
    s['text'] = 'Talk to %s at %s and accept An Earnest Proposition (the version for your spec)' % (
        giver, 'the High Seat' if A_ else 'Grommash Hold')
    S.append(s); choose += ids
    if A_:
        x, y = mobs([7430, 7431, 7432, 7433, 7434, 7443, 7444, 7445], WS)
        what = 'Collect 15 Winterspring Blood Samples from the Frostsabers and Shardtooth bears'
        obj = 'Winterspring Blood Sample'
        az = WS
    else:
        x, y = mobs([11735, 11736, 11737, 11738, 11739], SIL)
        what = 'Collect 15 Silithus Venom Samples from the scorpids'
        obj = 'Silithus Venom Sample'
        az = SIL
    s, _ = per_class('An Earnest Proposition', side, 'do', None, (az, x, y))
    s['text'], s['objText'] = where(az, what), obj
    S.append(s)
    s, _ = per_class('An Earnest Proposition', side, 'turnin',
                     lambda c, q: 'Bring the blood samples, your %s bracers and 20 gold to %s' % (SET[c], giver), G)
    S.append(s)

    sup = 8922 if A_ else 8923
    talk('accept', sup, G, giver)
    talk('turnin', sup, MUX, 'Mux Manascrambler in Gadgetzan')
    talk('accept', 8921, MUX, 'Mux Manascrambler')
    S.append(step('do', 8921, (BS,) + mobs([181098], BS, objects=True),
                  where(BS, 'Gather 25 Volcanic Ash from the ash piles'), objText='Volcanic Ash'))
    S.append(step('do', 8921, ah, 'At the auction house: get a Delicate Arcanite Converter, 4 Greater Eternal Essence '
                  'and 10 Stonescale Oil', tip='The converter is made by engineers; essences by enchanters (or '
                  'disenchanting); the oil by alchemists. All three are usually on the auction house. Mux also '
                  'wants 40 gold.'))
    talk('turnin', 8921, MUX, 'Mux Manascrambler', tip='40 gold.')
    talk('accept', 8924, MUX, 'Mux Manascrambler',
         tip='Mux gives you the Ectoplasmic Distiller and 8 Goblin Rocket Fuel to power it.')
    S.append(step('do', 8924, (WS,) + mobs([7523, 7524], WS),
                  where(WS, 'Use the Ectoplasmic Distiller near the Highborne ghosts by Lake Kel\'Theril for 12 Frozen Ectoplasm'),
                  objText='Frozen Ectoplasm'))
    S.append(step('do', 8924, (SIL,) + mobs([12178, 12179], SIL),
                  where(SIL, 'Use the Ectoplasmic Distiller near the Tortured Druids and Sentinels for 12 Scorched Ectoplasm'),
                  objText='Scorched Ectoplasm'))
    S.append(step('do', 8924, (EPL,) + mobs([8538, 8539, 8540, 8541, 8542], EPL),
                  where(EPL, 'Use the Ectoplasmic Distiller near the ghosts for 12 Stable Ectoplasm'),
                  objText='Stable Ectoplasm'))
    talk('turnin', 8924, MUX, 'Mux Manascrambler')
    talk('accept', 8925, MUX, 'Mux Manascrambler')
    S.append(step('do', 8925, (BS,) + npc(16043, BS), where(BS, 'Kill Magma Lord Bokk for his Magma Core')))
    talk('turnin', 8925, MUX, 'Mux Manascrambler')
    talk('accept', 8928, MUX, 'Mux Manascrambler')
    S.append(step('do', 8928, (WS,) + npc(16015, WS),
                  where(WS, "Buy a Fel Elemental Rod (40 gold) from Vi'el, the imp in the cave at the mouth of Darkwhisper Gorge")))
    talk('turnin', 8928, MUX, 'Mux Manascrambler')
    ret = 8977 if A_ else 8978
    talk('accept', ret, MUX, 'Mux Manascrambler', tip='He gives you the Extra-Dimensional Ghost Revealer. Keep it: '
                                                     'Anthion and Bodley are ghosts you only see with it.')
    talk('turnin', ret, G, giver)

    # --- Part 2: belt and gloves -----------------------------------------
    s, ids = per_class('Just Compensation', side, 'accept', None, G)
    s['text'] = 'Accept Just Compensation from %s (the version for your spec)' % giver
    S.append(s); choose += ids
    s, _ = per_class('Just Compensation', side, 'do',
                     lambda c, q: 'Have your %s in your bags' % (' and '.join(items_of(q)) if q else 'Dungeon Set 1 belt and gloves'), None)
    s['tip'] = 'Dungeon Set 1 drops in Scholomance, Stratholme and Blackrock Spire.'
    S.append(s)
    s, _ = per_class('Just Compensation', side, 'turnin', lambda c, q: 'Hand in Just Compensation to %s' % giver, G)
    S.append(s)

    # --- Part 3: Anthion -------------------------------------------------
    search = 8929 if A_ else 8930
    talk('accept', search, G, giver)
    S.append(step('turnin', search, ANTH, where(EPL, 'Use the Extra-Dimensional Ghost Revealer at the Stratholme gate and talk to Anthion Harmon')))
    S.append(step('accept', 8945, ANTH, where(EPL, 'Talk to Anthion Harmon')))
    S.append(step('do', 8945, STRAT, 'In Stratholme: reach Baron Rivendare within 45 minutes of opening the Gauntlet gate, so Ysida Harmon lives',
                  tip='A full Stratholme Undead-side run with a group. The timer starts when the gate opens.'))
    S.append(step('turnin', 8945, STRAT, 'In Stratholme: talk to Ysida Harmon in the Baron\'s room'))
    S.append(step('accept', 8946, STRAT, 'In Stratholme: talk to Ysida Harmon'))
    S.append(step('turnin', 8946, ANTH, where(EPL, "Give Ysida's Locket to Anthion Harmon")))
    S.append(step('accept', 8947, ANTH, where(EPL, 'Talk to Anthion Harmon')))
    S.append(step('do', 8947, ah, 'At the auction house: get 3 Dark Iron Bars, 20 Enchanted Leather, 3 Mooncloth and 4 Cured Rugged Hides',
                  tip='Or have crafters make them: smiths smelt the bars, enchanters make the leather, tailors the '
                      'mooncloth, leatherworkers cure the hides.'))
    S.append(step('turnin', 8947, ANTH, where(EPL, 'Bring the materials to Anthion Harmon')))
    S.append(step('accept', 8948, ANTH, where(EPL, 'Talk to Anthion Harmon')))
    S.append(step('turnin', 8948, DMW, 'In Dire Maul (west wing): bring the Banner of Provocation to Falrin Treeshaper in the library',
                  tip='You need the Crescent Key or a group to get in.'))
    S.append(step('accept', 8949, DMW, 'In Dire Maul: talk to Falrin Treeshaper'))
    S.append(step('do', 8949, DMN, 'Collect 25 Ogre Warbeads from the Gordok ogres in Dire Maul (north) or the Spirestone ogres in Lower Blackrock Spire'))
    S.append(step('turnin', 8949, DMW, 'In Dire Maul: bring the warbeads to Falrin Treeshaper',
                  tip='You choose the Beads of Ogre Mojo or the Beads of Ogre Might.'))
    S.append(step('accept', 8950, DMW, 'In Dire Maul: talk to Falrin Treeshaper'))
    S.append(step('do', 8950, DMW, "In Dire Maul (west wing): get a Jeering Spectre's Essence from the Eldreth ghosts",
                  objText="Jeering Spectre's Essence"))
    S.append(step('do', 8950, ah, 'At the auction house: get 4 Dark Runes and 8 Large Brilliant Shards',
                  tip='Dark Runes also drop from the casters in Scholomance.'))
    S.append(step('turnin', 8950, DMW, 'In Dire Maul: bring them to Falrin Treeshaper'))
    S.append(step('accept', 9015, DMW, 'In Dire Maul: talk to Falrin Treeshaper'))
    S.append(step('do', 9015, BRM, 'In Blackrock Depths: in the Ring of Law, plant the Banner of Provocation while High Justice '
                  'Grimstone reads your sentence, then defeat Theldren and his gladiators',
                  tip='Group fight. The Top Piece of Lord Valthalak\'s Amulet drops from Theldren.'))
    S.append(step('turnin', 9015, ANTH, where(EPL, 'Bring the Top Piece of the amulet to Anthion Harmon')))

    # --- Part 4: boots, legs, shoulders ----------------------------------
    s, ids = per_class("Anthion's Parting Words", side, 'accept', None, ANTH, by='finishedBy')
    s['text'] = where(EPL, "Accept Anthion's Parting Words from Anthion Harmon (the version for your spec)")
    s['tip'] = ('While you are in the Plaguelands: Quartermaster Miranda Breechlock at Light\'s Hope Chapel sells the '
                'Hallowed Brazier (Honored with the Argent Dawn, about 120 gold) you need a few steps from now.')
    S.append(s); choose += ids
    s, _ = per_class("Anthion's Parting Words", side, 'do',
                     lambda c, q: 'Have your %s in your bags' % (', '.join(items_of(q)) if q else 'Dungeon Set 1 boots, legs and shoulders'), None, by='finishedBy')
    S.append(s)
    s, _ = per_class("Anthion's Parting Words", side, 'turnin',
                     lambda c, q: "Hand in Anthion's Parting Words to %s" % giver, G, by='finishedBy')
    S.append(s)

    # --- Part 5: Bodley and the amulet -----------------------------------
    bod = 8960 if A_ else 9032
    BOD = BRM
    talk('accept', bod, G, giver)
    S.append(step('turnin', bod, BOD, 'In Blackrock Mountain: use the Extra-Dimensional Ghost Revealer by the Blackrock Spire '
                  'entrance and talk to Bodley'))
    S.append(step('accept', 8961, BOD, 'In Blackrock Mountain: talk to Bodley'))
    S.append(step('do', 8961, BRM, 'In Blackrock Depths: kill Lord Incendius for the Incendicite of Incendius',
                  objText='Incendicite'))
    S.append(step('do', 8961, BRM, 'In Upper Blackrock Spire: kill Pyroguard Emberseer for the Ember of Emberseer',
                  objText='Ember of Emberseer'))
    S.append(step('do', 8961, (EPL,) + npc(11536, EPL),
                  where(EPL, 'Buy a Hallowed Brazier from Quartermaster Miranda Breechlock at Light\'s Hope Chapel'),
                  objText='Hallowed Brazier', tip='Needs Honored with the Argent Dawn. About 120 gold.'))
    S.append(step('do', 8961, (BS, 72.6, 68.8), where(BS, 'Summon Asharell at the Forgotten Brazier and kill it for its ashes'),
                  tip='Bring a group. (Forever guides call this the Ash of Asharell. If your quest log asks for the '
                      'Cinder of Cynders instead, it is the Duke of Cynders in Silithus.)'))
    S.append(step('turnin', 8961, BOD, 'In Blackrock Mountain: bring the three relics and the brazier to Bodley'))

    comp = {'remains': (8962, 8986, (SIL,) + mobs([11730, 11731, 11732, 11733, 11734], SIL),
                        "Collect Druidical Remains from the elite silithids at Hive'Regal", 'Druidical Remains'),
            'starbreeze': (8963, 8985, (WS,) + mobs([7428, 7429], WS),
                           'Collect a Starbreeze Village Relic from the Frostmaul Giants and Preservers in Frostwhisper Gorge',
                           'Starbreeze Village Relic'),
            'sword': (8964, 8987, (EPL,) + mobs([9448], EPL),
                      "Collect a Brilliant Sword of Zealotry from the Scarlet Praetorians at Tyr's Hand",
                      'Brilliant Sword of Zealotry'),
            'ashes': (8965, 8988, (HB,) + mobs([7068, 7069, 7071, 7072, 7075], HB),
                      'Collect Soul Ashes of the Banished from the ghosts on Purgation Isle', 'Soul Ashes of the Banished')}
    boss = {'remains': (8966, 8989, BRM, "In Lower Blackrock Spire: use the Brazier of Beckoning in War Master Voone's room "
                        'to summon Mor Grayhoof, and kill him'),
            'starbreeze': (8967, 8990, DME, 'In Dire Maul (east wing): use the Brazier of Beckoning in the last area, '
                           "where Alzzin the Wildshaper stands, to summon Isalien, and kill her"),
            'sword': (8968, 8991, STRAT, "In Stratholme (living side): use the Brazier of Beckoning in Balnazzar's room to "
                      'summon Jarien and Sothos, and kill them'),
            'ashes': (8969, 8992, SCHOLO, "In Scholomance: use the Brazier of Beckoning in Ras Frostwhisper's room to "
                      'summon Kormok, and kill him')}
    first = {'DRUID': 'starbreeze', 'WARLOCK': 'starbreeze', 'HUNTER': 'sword', 'ROGUE': 'sword', 'MAGE': 'remains',
             'WARRIOR': 'remains', 'PALADIN': 'ashes', 'PRIEST': 'ashes', 'SHAMAN': 'ashes'}
    second = {'DRUID': 'remains', 'PALADIN': 'remains', 'SHAMAN': 'remains', 'HUNTER': 'ashes', 'WARLOCK': 'ashes',
              'MAGE': 'sword', 'PRIEST': 'sword', 'ROGUE': 'starbreeze', 'WARRIOR': 'starbreeze'}

    def by_class(t, pick, which, kind):
        over = {}
        for c in CLASSES:
            k = pick[c]
            if kind == 'comp':
                q = comp[k][which]
                at, text, obj = comp[k][2], where(comp[k][2][0], comp[k][3]), comp[k][4]
            else:
                q = boss[k][which]
                at, text, obj = boss[k][2], boss[k][3], None
            o = {'q': q}
            if t == 'do':
                o.update(az=at[0], x=at[1], y=at[2], text=text)
                o['indoors'] = at[3] if len(at) > 3 else None
            over[c] = {kk: v for kk, v in o.items() if v is not None}
        base = over['WARRIOR']
        s = step(t, base['q'], BOD if t != 'do' else None,
                 'In Blackrock Mountain: talk to Bodley' if t != 'do' else base['text'])
        if t == 'do':
            s.update({kk: base[kk] for kk in ('az', 'x', 'y') if kk in base})
        s['byClass'] = over
        return s

    S.append(by_class('accept', first, 0, 'comp'))
    S.append(by_class('do', first, 0, 'comp'))
    S.append(by_class('turnin', first, 0, 'comp'))
    s = by_class('accept', first, 0, 'boss')
    s['tip'] = 'Bodley gives you a Brazier of Beckoning to summon the boss. Bring a group.'
    S.append(s)
    S.append(by_class('do', first, 0, 'boss'))
    S.append(by_class('turnin', first, 0, 'boss'))
    S.append(step('accept', 8970, BOD, 'In Blackrock Mountain: talk to Bodley'))
    S.append(step('do', 8970, (DW,) + mobs([4364, 4366, 4368, 4370, 4371], DW),
                  where(DW, 'Gather 20 Bloodkelp on Alcaz Island from the baskets on the ground and the Strashaz naga'),
                  tip='The naga are level 59-62 elites; the baskets on the ground let you take much of it without fighting.'))
    S.append(step('turnin', 8970, BOD, 'In Blackrock Mountain: bring the Bloodkelp to Bodley'))
    S.append(by_class('accept', second, 1, 'comp'))
    S.append(by_class('do', second, 1, 'comp'))
    S.append(by_class('turnin', second, 1, 'comp'))
    s = by_class('accept', second, 1, 'boss')
    s['tip'] = 'A second boss with the Brazier of Beckoning. Bring a group.'
    S.append(s)
    S.append(by_class('do', second, 1, 'boss'))
    S.append(by_class('turnin', second, 1, 'boss'))
    S.append(step('accept', 8994, BOD, 'In Blackrock Mountain: talk to Bodley'))
    S.append(step('do', 8994, BRM, 'In Blackrock Mountain and Lower or Upper Blackrock Spire: collect 40 Blackrock Bracers '
                  'from the Scarshield and Firebrand orcs', objText='Blackrock Bracer'))
    S.append(step('do', 8994, ah, 'At the auction house: get a Flask of Supreme Power', objText='Flask of Supreme Power',
                  tip='Alchemists make it from 30 Dreamfoil, 10 Mountain Silversage, 1 Black Lotus and 1 Crystal Vial.'))
    S.append(step('turnin', 8994, BOD, 'In Blackrock Mountain: bring the bracers and the flask to Bodley'))
    S.append(step('accept', 8995, BOD, 'In Blackrock Mountain: talk to Bodley'))
    S.append(step('do', 8995, BRM, "In Upper Blackrock Spire: use the Brazier of Beckoning in The Beast's room to summon "
                  "Lord Valthalak, kill him, then use Lord Valthalak's Amulet on his corpse",
                  tip='Bring a group.'))
    S.append(step('turnin', 8995, BRM, 'In Upper Blackrock Spire: give the amulet to the Spirit of Lord Valthalak'))
    S.append(step('accept', 8996, BRM, 'In Upper Blackrock Spire: talk to the Spirit of Lord Valthalak'))
    S.append(step('turnin', 8996, BOD, 'In Blackrock Mountain: give the Brazier of Beckoning to Bodley',
                  tip='He gives you a Brazier of Invocation. The Ghost Revealer is no longer needed.'))
    back = 8997 if A_ else 8998
    S.append(step('accept', back, BOD, 'In Blackrock Mountain: talk to Bodley'))
    talk('turnin', back, G, giver)

    # --- Part 6: helm and chest ------------------------------------------
    s, ids = per_class('Saving the Best for Last', side, 'accept', None, G)
    s['text'] = 'Accept Saving the Best for Last from %s (the version for your spec)' % giver
    S.append(s); choose += ids
    s, _ = per_class('Saving the Best for Last', side, 'do',
                     lambda c, q: 'Have your %s in your bags' % (' and '.join(items_of(q)) if q else 'Dungeon Set 1 helm and chest'), None)
    S.append(s)
    s, _ = per_class('Saving the Best for Last', side, 'turnin',
                     lambda c, q: 'Hand in Saving the Best for Last to %s: your Dungeon Set 2 is complete' % giver, G)
    S.append(s)
    return S, choose


# --- Lua --------------------------------------------------------------------
def lua(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, int): return str(v)
    if isinstance(v, float): return ('%.2f' % v).rstrip('0').rstrip('.')
    if isinstance(v, str): return '"' + v.replace('\\', '\\\\').replace('"', '\\"') + '"'
    if isinstance(v, list): return '{ ' + ', '.join(lua(x) for x in v) + ' }'
    if isinstance(v, dict):
        keys = [k for k in ORDER if k in v] + sorted(k for k in v if k not in ORDER)
        return '{ ' + ', '.join('%s = %s' % (k, lua(v[k])) for k in keys if v[k] is not None) + ' }'
    raise TypeError(v)


ORDER = ['t', 'q', 'qs', 'az', 'x', 'y', 'text', 'objText', 'indoors', 'tip', 'cut', 'byClass']


def main():
    out = ['-- The Dungeon Set 2 (Tier 0.5) chain, written by tools/qdb/tier05.py. Do not edit by hand.',
           '-- Sources: warcrafttavern.com/forever/guides/dungeon-set-2-quests/, the QuestieDB Forever dataset.',
           '-- Only on when you choose it in the chapter picker (pinOnly). Group content: its elite quests are in (group).',
           'local _, WF = ...', '']
    choose = []
    for side, key in (('Alliance', 'T05-A'), ('Horde', 'T05-H')):
        steps, ch = plan(side)
        choose += ch
        out.append('WF:AddGuide({')
        out.append('    key = %s, faction = %s, pinOnly = true, group = true, levels = { 58, 60 },' % (lua(key), lua(side)))
        out.append('    ord = { EK = 999, K = 999 },')
        out.append('    title = "Level 60: Dungeon Set 2 (Tier 0.5) quest chain",')
        out.append('    steps = {')
        for s in steps:
            s = {k: v for k, v in s.items() if v is not None}
            out.append('        %s,' % lua(s))
        out.append('    },')
        out.append('})')
        out.append('')
    out.append('WF:AddChoose(%s)' % lua(sorted(set(choose))))
    path = os.path.join(sys.argv[1], 'Guides', 'Tier05.lua')
    open(path, 'w').write('\n'.join(out) + '\n')
    print('wrote', path, 'choose', len(set(choose)))


if __name__ == '__main__':
    main()
