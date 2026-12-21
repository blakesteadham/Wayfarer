#!/usr/bin/env python3
"""Writes Guides/Professions.lua: profession quest chapters.

Chapters you choose yourself (/wf prof <name>, or the chapter picker), one per
specialization or skill-cap quest chain and faction. Quest IDs (with Forever's
re-numbered copies), givers, hand-ins, objectives and prerequisites come from
the QuestieDB Forever data; positions are the NPCs' spawns in that data. The
steps the data cannot describe (choosing a specialization at a trainer,
buying plans, where to fish, how a dungeon target is summoned) are written
from public sources, named next to each chapter below. Where a source says
nothing, nothing is written.

Two step kinds of their own (engine: Core.lua):
  skill  done when the profession reaches `rank` (or the quests in `untilq`
         are already taken)
  learn  done when the recipe(s) are known (noted from the game), or the quest
         in `forq` no longer needs them (its items are collected, or it is in)

    python3 profs.py ADDON_DIR
"""
import json, os, sys

DB = json.load(open(os.environ.get('WF_DATA', '/home/claude/data/forever.json')))
Q, N, I = DB['quests'], DB['npcs'], DB['items']

BS, LW, ENG, FA, FISH, COOK = 164, 165, 202, 129, 356, 185


def npc(nid):
    """(area, x, y) of an NPC's first spawn."""
    sp = (N[str(nid)].get('spawns') or {})
    for z, pts in sp.items():
        for p in pts:
            if p and p[0] >= 0:
                return int(z), p[0], p[1]
    raise KeyError('no spawn for npc %s' % nid)


def npcn(name):
    """(area, x, y) of the NPC with this name (the one that has a spawn)."""
    for k, n in N.items():
        if n.get('name') == name and (n.get('spawns') or {}):
            try:
                return npc(int(k))
            except KeyError:
                pass
    raise KeyError('no NPC named %s with a spawn' % name)


def spot(zone, x, y):
    return zone, x, y


def centroid(nids, zone, xmin=None):
    pts = []
    for nid in nids:
        for p in ((N.get(str(nid)) or {}).get('spawns') or {}).get(str(zone), []) or []:
            if p and p[0] >= 0 and (xmin is None or p[0] >= xmin):
                pts.append(p)
    if not pts:
        raise KeyError('no spawns for %s in %s' % (nids, zone))
    # the spawn nearest the middle, so the point is somewhere a mob stands
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    best = min(pts, key=lambda p: (p[0] - cx) ** 2 + (p[1] - cy) ** 2)
    return int(zone), best[0], best[1]


def qcheck(*ids):
    for i in ids:
        assert str(i) in Q, 'quest %s not in the data' % i
    return list(ids)


def S(t, where=None, **kw):
    st = {'t': t}
    if where:
        st['az'], st['x'], st['y'] = where[0], round(where[1], 2), round(where[2], 2)
    st.update(kw)
    return st


def acc(qs, where, text, **kw):
    return S('accept', where, q=qs[0], qs=qs, text=text, **kw)


def do(qs, where, text, **kw):
    return S('do', where, q=qs[0], qs=qs, text=text, **kw)


def turn(qs, where, text, **kw):
    return S('turnin', where, q=qs[0], qs=qs, text=text, **kw)


# ------------------------------------------------------------------ Lua out

def lua(v, ind=''):
    if isinstance(v, bool):
        return 'true' if v else 'false'
    if isinstance(v, (int, float)):
        return repr(v) if isinstance(v, int) else ('%g' % v)
    if isinstance(v, str):
        return '"' + v.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'
    if isinstance(v, list):
        return '{ ' + ', '.join(lua(x) for x in v) + ' }'
    if isinstance(v, dict):
        return '{ ' + ', '.join('%s = %s' % (k, lua(x)) for k, x in v.items()) + ' }'
    raise TypeError(v)


ORDER = ['t', 'q', 'qs', 'untilq', 'forq', 'skill', 'rank', 'recipe', 'objText', 'az', 'x', 'y', 'indoors', 'text', 'tip']


def step_lua(st):
    keys = [k for k in ORDER if k in st] + [k for k in st if k not in ORDER]
    return '{ ' + ', '.join('%s = %s' % (k, lua(st[k])) for k in keys) + ' }'


CHAPTERS = []
CHOOSE = []


def chapter(key, faction, word, prof, skill, title, quest, levels, steps, sources, group=False):
    CHAPTERS.append(dict(key='PROF-%s-%s' % (key, faction[0]), faction=faction, word=word, prof=prof, skill=skill,
                         title=title, quest=quest, levels=levels, steps=steps, sources=sources, group=group))


SPEC_WHY = 'is a specialization choice, so it was not accepted for you. Accept it yourself if it is the one you want.'

# ====================================================================
# Blacksmithing
# ====================================================================
# Sources: wow-professions.com/forever/weaponsmith-specialization and
# /armorsmith-specialization (level 40 and Blacksmithing 200; talk to Myolor
# Sunderfury / Krathok Moltenfist first; the items only have to be in your
# bags; plan vendors; material lists; the Mithril Order chain; the three
# master quests in Everlook). Heavy Mithril Axe and Big Black Mace are taught
# by trainers (warcrafttavern.com classic specialization guide; the Forever
# page names Saru Steelfury and Brikk Keencraft). Massive Iron Axe plans are
# in limited supply (warcrafttavern.com).
WEAPON_A = qcheck(5284, 82662)
WEAPON_H = qcheck(5302)
ARMOR_A = qcheck(5283, 85713)
ARMOR_H = qcheck(5301, 85712)
CHOOSE.append((WEAPON_A + WEAPON_H + ARMOR_A + ARMOR_H + qcheck(5305, 8869, 5306, 5307), SPEC_WHY))

WEAPON_MATS = ('Or buy the weapons: only having them in your bags counts. Materials for all 12: 56 Mithril Bar, 32 Steel Bar, '
               '56 Iron Bar, 16 Gold Bar, 16 Heavy Grinding Stone, 4 Solid Grinding Stone, 12 Lesser Moonstone, 4 Citrine, '
               '2 Black Pearl, 8 Shadowgem, 28 Heavy Leather, 4 Thick Leather, 16 Strong Flux (from the Blacksmithing '
               'supplies vendor by your trainer).')
WEAPON_ITEMS = '4 Moonsteel Broadsword, 4 Massive Iron Axe, 2 Heavy Mithril Axe, 2 Big Black Mace'
NEXT_MASTER = ('At Blacksmithing 250 and level 50 you can become a Master Axesmith, Hammersmith or Swordsmith: '
               '/wf prof axesmith, hammersmith or swordsmith.')

for fac in ('Alliance', 'Horde'):
    A = fac == 'Alliance'
    W = WEAPON_A if A else WEAPON_H
    trainer = npcn('Bengus Deepforge') if A else npcn('Saru Steelfury')
    chooser = npcn('Myolor Sunderfury') if A else npcn('Krathok Moltenfist')
    giver = npcn('Ironus Coldsteel') if A else npcn('Borgosh Corebender')
    chooser_n = 'Myolor Sunderfury' if A else 'Krathok Moltenfist'
    giver_n = 'Ironus Coldsteel' if A else 'Borgosh Corebender'
    city = 'at the Great Forge' if A else 'in the Valley of Honor'
    plans = [
        S('learn', npcn('Zarena Cromwind'), recipe='Moonsteel Broadsword', objText='Moonsteel Broadsword', forq=W,
          text='In Booty Bay: buy Plans: Moonsteel Broadsword from Zarena Cromwind and learn it (needs Blacksmithing 180)',
          tip='Buying the weapons instead? Skip the recipe steps (Skip).'),
        S('learn', npcn('Brikk Keencraft'), recipe=['Big Black Mace'] + (['Heavy Mithril Axe'] if A else []), forq=W,
          text='In Booty Bay: learn Big Black Mace' + (' and Heavy Mithril Axe' if A else '') + ' from Brikk Keencraft, the Master Blacksmith'),
        S('learn', npcn('Jaquilina Dramet') if A else npcn('Vharr'), recipe='Massive Iron Axe', objText='Massive Iron Axe', forq=W,
          text=('In Stranglethorn: buy Plans: Massive Iron Axe from Jaquilina Dramet at Nesingwary\'s camp'
                if A else 'In Stranglethorn: buy Plans: Massive Iron Axe from Vharr at Grom\'gol') + ' (needs Blacksmithing 185)',
          tip='Only a few are in stock at a time; if they are gone, they come back after a while.'),
    ]
    if not A:
        plans.insert(0, S('learn', npcn('Saru Steelfury'), recipe='Heavy Mithril Axe', objText='Heavy Mithril Axe', forq=W,
                          text='Learn Heavy Mithril Axe from Saru Steelfury, the Artisan Blacksmith'))
        # Horde: Grom'gol first, then Booty Bay
        plans = [plans[0], plans[3], plans[1], plans[2]]
    chapter('WEAPONSMITH', fac, 'weaponsmith', 'Blacksmithing', BS,
            'Blacksmithing: become a Weaponsmith', 'The Way of the Weaponsmith', [40, 60], [
                S('skill', trainer, skill=BS, rank=200, untilq=W,
                  text='Get Blacksmithing to 200 (you also need level 40)',
                  tip='The Way of the Weaponsmith is offered from Blacksmithing 200 and level 40.'),
                S('goto', chooser, untilq=W,
                  text='Talk to %s %s and choose "I wish to become a weaponsmith"' % (chooser_n, city),
                  tip='Without this the quest is not offered. Weaponsmith and Armorsmith exclude each other.'),
                acc(W, giver, 'Talk to %s and accept The Way of the Weaponsmith' % giver_n),
            ] + plans + [
                do(W, giver, 'Make the 12 weapons and have them in your bags: ' + WEAPON_ITEMS, tip=WEAPON_MATS),
                turn(W, giver, 'Hand the weapons to %s: you are a Weaponsmith' % giver_n, tip=NEXT_MASTER),
            ], 'wow-professions.com/forever/weaponsmith-specialization; QuestieDB Forever')

    R = ARMOR_A if A else ARMOR_H
    agiver = npcn('Grumnus Steelshaper') if A else npcn('Okothos Ironrager')
    agiver_n = 'Grumnus Steelshaper' if A else 'Okothos Ironrager'
    chapter('ARMORSMITH', fac, 'armorsmith', 'Blacksmithing', BS,
            'Blacksmithing: become an Armorsmith', 'The Art of the Armorsmith', [40, 60], [
                S('skill', trainer, skill=BS, rank=200, untilq=R,
                  text='Get Blacksmithing to 200 (you also need level 40)'),
                S('goto', chooser, untilq=R,
                  text='Talk to %s %s and choose "I wish to become an armorsmith"' % (chooser_n, city),
                  tip='Without this the quest is not offered. Weaponsmith and Armorsmith exclude each other.'),
                acc(R, agiver, 'Talk to %s and accept The Art of the Armorsmith' % agiver_n),
                do(R, agiver, 'Have 4 Ornate Mithril Helms, 2 Ornate Mithril Boots and 1 Ornate Mithril Breastplate in your bags',
                   tip='The plans come from the Mithril Order chain (/wf prof mithril). Or have someone make them, or buy '
                       'them: only having them counts.'),
                turn(R, agiver, 'Hand the armor to %s: you are an Armorsmith' % agiver_n),
            ], 'wow-professions.com/forever/armorsmith-specialization; QuestieDB Forever')

    # The Mithril Order: the plans for the Ornate Mithril pieces.
    mo = []
    if A:
        hank = npcn('Hank the Hammer')
        O1 = qcheck(2758, 80241)
        mo += [S('skill', npcn('Bengus Deepforge'), skill=BS, rank=185, untilq=O1 + qcheck(2759, 2760),
                 text='Get Blacksmithing to 185 (you also need level 40)'),
               acc(O1, hank, 'In Stormwind: accept The Origins of Smithing from Hank the Hammer'),
               do(O1, hank, 'Make 6 Golden Scale Bracers'),
               turn(O1, hank, 'Bring the 6 Golden Scale Bracers to Hank the Hammer'),
               acc(qcheck(2759), hank, 'Accept In Search of Galvan from Hank the Hammer')]
        intro = qcheck(2759)
    else:
        aturk, ox = npcn('Aturk the Anvil'), npcn('Ox')
        O1 = qcheck(2756)
        mo += [S('skill', npcn('Saru Steelfury'), skill=BS, rank=185, untilq=O1 + qcheck(2757, 2760),
                 text='Get Blacksmithing to 185 (you also need level 40)'),
               acc(O1, aturk, 'Accept The Old Ways from Aturk the Anvil'),
               do(O1, aturk, 'Make 4 Steel Breastplates and 4 Steel Plate Helms'),
               turn(O1, aturk, 'Bring them to Aturk the Anvil'),
               acc(qcheck(2757), ox, 'Accept Booty Bay or Bust! from Ox')]
        intro = qcheck(2757)
    mcg, galvan, trenton = npcn('McGavan'), npcn('Galvan the Ancient'), npcn('Trenton Lighthammer')
    MO, SM, SD, IM, FP, EX = (qcheck(2760), qcheck(2761), qcheck(2762), qcheck(2763), qcheck(2764), qcheck(2765))
    GH, WF_, MK, LOST = qcheck(2771), qcheck(2772), qcheck(2773), qcheck(3321)
    mo += [
        turn(intro, mcg, 'In Booty Bay: talk to McGavan, up the cave path behind the shops'),
        acc(MO, mcg, 'Accept The Mithril Order from McGavan'),
        turn(MO, galvan, 'In Stranglethorn: find Galvan the Ancient'),
        acc(SM, galvan, 'Accept Smelt On, Smelt Off'),
        acc(SD, galvan, 'Accept The Great Silver Deceiver'),
        acc(IM, galvan, 'Accept The Art of the Imbue'),
        turn(SM, galvan, 'Give Galvan 40 Mithril Bars and 40 Iron Bars (Plans: Ornate Mithril Pants)'),
        turn(SD, galvan, 'Give Galvan 40 Mithril Bars and 5 Truesilver Bars (Plans: Ornate Mithril Gloves)'),
        turn(IM, galvan, 'Give Galvan 40 Mithril Bars and 4 Citrines (Plans: Ornate Mithril Shoulders)'),
        acc(EX, galvan, 'Accept Expert Blacksmith! from Galvan'),
        turn(EX, galvan, 'Claim your reward from Galvan'),
        acc(FP, galvan, 'Accept Galvan\'s Finest Pupil',
            tip='You need all three of Galvan\'s plans: finish all three before you leave him.'),
        S('learn', npcn('Brikk Keencraft'), recipe=['Mithril Coif', 'Heavy Mithril Boots', 'Heavy Mithril Breastplate'], forq=GH + WF_ + MK,
          text='In Booty Bay: learn Mithril Coif, Heavy Mithril Boots and Heavy Mithril Breastplate from Brikk Keencraft (Blacksmithing 210)'),
        turn(FP, trenton, 'In Gadgetzan: talk to Trenton Lighthammer by the forge'),
        acc(GH, trenton, 'Accept A Good Head On Your Shoulders'),
        acc(WF_, trenton, 'Accept The World At Your Feet'),
        acc(MK, trenton, 'Accept The Mithril Kid'),
        do(GH, trenton, 'Make 2 Mithril Coifs and 1 Ornate Mithril Shoulders'),
        do(WF_, trenton, 'Make 2 Heavy Mithril Boots and 1 Ornate Mithril Pants'),
        do(MK, trenton, 'Make 2 Heavy Mithril Breastplates and 1 Ornate Mithril Gloves'),
        turn(GH, trenton, 'Hand A Good Head On Your Shoulders to Trenton (Plans: Ornate Mithril Helm)'),
        turn(WF_, trenton, 'Hand The World At Your Feet to Trenton (Plans: Ornate Mithril Boots)'),
        turn(MK, trenton, 'Hand The Mithril Kid to Trenton'),
        acc(LOST, trenton, 'Accept Did You Lose This? from Trenton'),
        do(LOST, trenton, 'Wait while Trenton finishes his work'),
        turn(LOST, trenton, 'Talk to Trenton Lighthammer',
             tip='With the Ornate Mithril plans you can make what The Art of the Armorsmith asks for: /wf prof armorsmith.'),
    ]
    chapter('MITHRIL', fac, 'mithril', 'Blacksmithing', BS,
            'Blacksmithing: the Mithril Order (Ornate Mithril plans)', 'The Mithril Order', [40, 60], mo,
            'wow-professions.com/forever/armorsmith-specialization; QuestieDB Forever')

    # Master Axesmith, Hammersmith, Swordsmith (Everlook, Winterspring).
    # Summoning: the Crimson Hammersmith appears when you click the
    # Blacksmithing Plans on the floor on the way to Cannon Master Willey
    # (icy-veins.com Stratholme guides); the Black Guard Swordsmith when you
    # pick up the Blacksmithing Plans by Baroness Anastari's ziggurat
    # (icy-veins.com; warcraft.wiki.gg Corruption).
    brm = spot(46, 29.4, 38.3) if A else spot(51, 34.8, 85.3)     # QuestieDB Forever dungeons.lua
    gate, service = spot(139, 26.52, 10.36), spot(139, 41.45, 17.74)
    for word, who, qs, where, indoors, text, tip, title in [
        ('axesmith', 11192, qcheck(5306), brm, 'Blackrock Spire',
         'In Lower Blackrock Spire: kill Shadow Hunter Vosh\'gajin for Vosh\'gajin\'s Snakestone', None,
         'Blacksmithing: Master Axesmith (Snakestone of the Shadow Huntress)'),
        ('hammersmith', 11191, qcheck(5305, 8869), gate, 'Stratholme',
         'In Stratholme (main gate side): click the Blacksmithing Plans on the floor on the way to Cannon Master Willey, '
         'then kill the Crimson Hammersmith for his apron', 'He is an elite; clear the area first.',
         'Blacksmithing: Master Hammersmith (Sweet Serenity)'),
        ('swordsmith', 11193, qcheck(5307), service, 'Stratholme',
         'In Stratholme (service entrance side): pick up the Blacksmithing Plans on the floor by Baroness Anastari\'s '
         'ziggurat, then kill the Black Guard Swordsmith for the Insignia of the Black Guard',
         'He appears right by the plans: clear the area first.',
         'Blacksmithing: Master Swordsmith (Corruption)')]:
        giver = npc(who)
        name = N[str(who)]['name']
        chapter(word.upper(), fac, word, 'Blacksmithing', BS, title, Q[str(qs[0])]['name'], [50, 60], [
            S('skill', giver, skill=BS, rank=250, untilq=qs,
              text='Get Blacksmithing to 250 (you must be a Weaponsmith, and level 50)'),
            acc(qs, giver, 'In Everlook: accept %s from %s' % (Q[str(qs[0])]['name'], name)),
            do(qs, where, text, indoors=indoors, **({'tip': tip} if tip else {})),
            turn(qs, giver, 'In Everlook: bring it to %s' % name),
        ], 'wow-professions.com/forever/weaponsmith-specialization; icy-veins.com; QuestieDB Forever', group=True)

# ====================================================================
# Engineering: Gnome or Goblin (from the data: givers, items, the pledge)
# ====================================================================
GNOME_INTRO_A, GNOME_INTRO_H = qcheck(3632, 3630, 3634), qcheck(3637, 3635)
GOBLIN_INTRO_A, GOBLIN_INTRO_H = qcheck(3629, 4181, 3633), qcheck(3633, 3526)
CHOOSE.append((sorted(set(GNOME_INTRO_A + GNOME_INTRO_H + GOBLIN_INTRO_A + GOBLIN_INTRO_H + qcheck(3638, 3640, 3642))), SPEC_WHY))
for fac in ('Alliance', 'Horde'):
    A = fac == 'Alliance'
    intro_npc = npcn('Springspindle Fizzlegear') if A else npcn('Tinkerwiz')
    intro_n = 'In Ironforge: accept %s from Springspindle Fizzlegear' if A else 'In Ratchet: accept %s from Tinkerwiz'
    for word, title, intro, pledge, show, boss, boss_n, items in [
        ('gnome', 'Engineering: become a Gnomish Engineer', GNOME_INTRO_A if A else GNOME_INTRO_H,
         qcheck(3640) if A else qcheck(3642), qcheck(3641) if A else qcheck(3643),
         npcn('Tinkmaster Overspark') if A else npcn('Oglethorpe Obnoticus'), 'Tinkmaster Overspark' if A else 'Oglethorpe Obnoticus',
         '6 Mithril Tubes, an Accurate Scope and 2 Advanced Target Dummies'),
        ('goblin', 'Engineering: become a Goblin Engineer', GOBLIN_INTRO_A if A else GOBLIN_INTRO_H,
         qcheck(3638), qcheck(3639), npcn('Nixx Sprocketspring'),
         'Nixx Sprocketspring', '20 Big Iron Bombs, 20 Solid Dynamite and 5 Explosive Sheep')]:
        name = 'Gnome Engineering' if word == 'gnome' else 'Goblin Engineering'
        chapter(word.upper(), fac, word, 'Engineering', ENG, title, name, [30, 60], [
            S('skill', intro_npc, skill=ENG, rank=200, untilq=intro + pledge + show,
              text='Get Engineering to 200 (you also need level 30)'),
            acc(intro, intro_npc, intro_n % name),
            turn(intro, boss, 'Bring the Manual of Engineering Disciplines to %s' % boss_n),
            acc(pledge, boss, 'Accept The Pledge of Secrecy from %s' % boss_n,
                tip='Gnome and Goblin Engineering exclude each other: signing the pledge is the choice.'),
            do(pledge, boss, 'Right-click the Pledge of Secrecy in your bags'),
            turn(pledge, boss, 'Talk to %s again' % boss_n),
            acc(show, boss, 'Accept Show Your Work'),
            do(show, boss, 'Make (or buy) %s' % items),
            turn(show, boss, 'Bring them to %s' % boss_n),
        ], 'QuestieDB Forever')

# ====================================================================
# Leatherworking: Dragonscale, Elemental, Tribal (from the data)
# ====================================================================
CHOOSE.append((qcheck(5141, 5143, 5144, 5145, 5146, 5148), SPEC_WHY))
for fac in ('Alliance', 'Horde'):
    A = fac == 'Alliance'
    specs = [
        ('dragonscale', qcheck(5141) if A else qcheck(5145), npcn('Peter Galen') if A else npcn('Thorkaf Dragoneye'),
         'Bring 2 Tough Scorpid Breastplates, 2 Tough Scorpid Gloves and 10 Worn Dragonscales', []),
        ('elemental', qcheck(5144) if A else qcheck(5146), npcn('Sarah Tanner') if A else npcn('Brumn Winterhoof'),
         'Bring 2 Heart of Fire, 2 Globe of Water, 2 Core of Earth and 2 Breath of Wind', []),
    ]
    # Tribal needs Master of the Wild Leather first (Feralas).
    if A:
        pratt, tel = npcn('Pratt McGrubben'), npcn('Telonis')
        WL = [qcheck(2847), qcheck(2848), qcheck(2849), qcheck(2850), qcheck(2851), qcheck(2852), qcheck(2853)]
        who, master_n = 'Pratt McGrubben in Feathermoon Stronghold', 'Telonis in Darnassus'
    else:
        pratt, tel = npcn('Jangdor Swiftstrider'), npcn('Una')
        WL = [qcheck(2854), qcheck(2855), qcheck(2856), qcheck(2857), qcheck(2858), qcheck(2859), qcheck(2860)]
        who, master_n = 'Jangdor Swiftstrider in Camp Mojache', 'Una in Thunder Bluff'
    wild = [acc(WL[0], pratt, 'In Feralas: accept Wild Leather Armor from ' + who),
            do(WL[0], pratt, 'Have 10 Thick Leather'),
            turn(WL[0], pratt, 'Hand in Wild Leather Armor')]
    for q in WL[1:6]:
        qd = Q[str(q[0])]
        wild += [acc(q, pratt, 'Accept ' + qd['name']),
                 do(q, pratt, (qd.get('objectivesText') or [''])[0].split(' to ')[0]),
                 turn(q, pratt, 'Hand in ' + qd['name'])]
    wild += [acc(WL[6], pratt, 'Accept Master of the Wild Leather'),
             turn(WL[6], tel, 'Give the letter to ' + master_n)]
    tribal = qcheck(5143) if A else qcheck(5148)
    specs.append(('tribal', tribal, npcn('Caryssia Moonhunter') if A else npcn("Se'Jib"),
                  'Bring a Wild Leather Vest and a Wild Leather Helmet', wild))
    for word, qs, giver, need, pre in specs:
        qd = Q[str(qs[0])]
        name = qd['name']
        z = giver[0]
        chapter(word.upper(), fac, word, 'Leatherworking', LW, 'Leatherworking: ' + name, name, [40, 60],
                [S('skill', (pre[0]['az'], pre[0]['x'], pre[0]['y']) if pre else giver, skill=LW, rank=225,
                   untilq=sorted(set(qs + ([q for st in pre for q in st.get('qs', [])] if pre else []))),
                   text='Get Leatherworking to 225 (you also need level 40)')]
                + pre +
                [acc(qs, giver, 'Accept %s from %s' % (name, N[str(int(qd['startedBy'][0][0]))]['name']),
                     tip='Dragonscale, Elemental and Tribal Leatherworking exclude each other.'),
                 do(qs, giver, need),
                 turn(qs, giver, 'Hand in ' + name)],
                'QuestieDB Forever')

# ====================================================================
# First Aid: Triage (225 -> 300)
# Sources: warcraft.wiki.gg Triage/Artisan First Aid quest guide (bandage the
# critically injured first, then badly injured, then injured; 15 saved
# before 6 die); destructoid.com (level 35 and First Aid 225 in Forever).
# ====================================================================
for fac in ('Alliance', 'Horde'):
    A = fac == 'Alliance'
    pre = qcheck(6625) if A else qcheck(6623)
    tri = qcheck(6624) if A else qcheck(6622)
    start = npcn('Nissa Firestone') if A else npcn('Arnok')
    doc = npcn('Doctor Gustaf VanHowzen') if A else npcn('Doctor Gregory Victor')
    doc_n = 'Doctor Gustaf VanHowzen in Theramore' if A else 'Doctor Gregory Victor in Hammerfall'
    chapter('TRIAGE', fac, 'triage', 'First Aid', FA, 'First Aid: Triage (to 300)', 'Triage', [35, 60], [
        S('skill', start, skill=FA, rank=225, untilq=pre + tri, text='Get First Aid to 225 (you also need level 35)'),
        acc(pre, start, 'Accept %s from %s' % (Q[str(pre[0])]['name'], N[str(int(Q[str(pre[0])]['startedBy'][0][0]))]['name'])),
        turn(pre, doc, 'Talk to ' + doc_n),
        acc(tri, doc, 'Accept Triage: you get the Triage Bandages'),
        do(tri, doc, 'Save 15 patients before 6 die: critically injured first, then badly injured, then injured',
           tip='Put the Triage Bandages on an action button and stand between the beds so you reach every patient without moving.'),
        turn(tri, doc, 'Hand in Triage: First Aid can go to 300'),
    ], 'warcraft.wiki.gg Triage/Artisan First Aid quest guide; QuestieDB Forever')

# ====================================================================
# Fishing: Nat Pagle (225 -> 300)
# Source: warcraft.wiki.gg Nat Pagle, Angler Extreme (fishing skill 225; the
# four fish and where: Feralas 62,51; Desolace 25,77; Stranglethorn 33,32;
# Swamp of Sorrows 93,40), Feralas Ahi (only in the Verdantis River).
# ====================================================================
NAT = qcheck(6607)
for fac in ('Alliance', 'Horde'):
    A = fac == 'Alliance'
    pre = qcheck(6609) if A else qcheck(6608)
    start = npcn('Grimnur Stonebrand') if A else npcn('Lumak')
    nat = npcn('Nat Pagle')
    chapter('FISHING', fac, 'fishing', 'Fishing', FISH, 'Fishing: Nat Pagle (to 300)', 'Nat Pagle, Angler Extreme', [35, 60], [
        S('skill', start, skill=FISH, rank=225, untilq=pre + NAT, text='Get Fishing to 225 (you also need level 35)'),
        acc(pre, start, 'Accept %s from %s' % (Q[str(pre[0])]['name'], N[str(int(Q[str(pre[0])]['startedBy'][0][0]))]['name'])),
        turn(pre, nat, 'In Dustwallow Marsh: find Nat Pagle on the little island south of Theramore'),
        acc(NAT, nat, 'Accept Nat Pagle, Angler Extreme'),
        do(NAT, spot(8, 93, 40), 'In the Swamp of Sorrows: fish a Misty Reed Mahi Mahi from the Misty Reed Strand',
           objText='Misty Reed Mahi Mahi', tip='The zone label by your minimap must show the strand\'s name. A lure helps.'),
        do(NAT, spot(33, 33, 32), 'In Stranglethorn: fish a Savage Coast Blue Sailfin on the Savage Coast',
           objText='Savage Coast Blue Sailfin'),
        do(NAT, spot(405, 25, 77), 'In Desolace: fish a Sar\'theris Striker on the Sar\'theris Strand',
           objText="Sar'theris Striker"),
        do(NAT, spot(357, 62, 51), 'In Feralas: fish a Feralas Ahi in the Verdantis River', objText='Feralas Ahi',
           tip='Only in the Verdantis River, west of Camp Mojache: check the label by your minimap.'),
        turn(NAT, nat, 'Bring the four fish to Nat Pagle: Fishing can go to 300'),
    ], 'warcraft.wiki.gg Nat Pagle, Angler Extreme; QuestieDB Forever')

# ====================================================================
# Cooking: Clamlette Surprise (225 -> 300)
# Sources: classicdb.ch quest 6610 (Giant Eggs from Rocs in Tanaris or other
# large birds; Zesty Clam Meat from Big-mouth Clams), wowpedia Zesty Clam
# Meat (murlocs, crabs and naga on the east coast of the Swamp of Sorrows);
# Alterac Swiss vendors from the QuestieDB data.
# ====================================================================
CLAM = qcheck(6610)
rocs = centroid([5428, 5429, 5430], 440)
clams = centroid([750, 751, 752], 8, xmin=80)
for fac in ('Alliance', 'Horde'):
    A = fac == 'Alliance'
    pre = qcheck(6612) if A else qcheck(6611)
    start = npcn('Daryl Riknussun') if A else npcn('Zamja')
    dirge = npcn('Dirge Quikcleave')
    swiss = ([S('do', npcn('Dwane Wertle'), q=CLAM[0], qs=CLAM, objText='Alterac Swiss',
                text='In Theramore: buy Alterac Swiss from Dwane Wertle')] if A else
             [S('do', dirge, q=CLAM[0], qs=CLAM, objText='Alterac Swiss',
                text='Get the Alterac Swiss (Auction House, or a cheese vendor)')])
    chapter('COOKING', fac, 'cooking', 'Cooking', COOK, 'Cooking: Clamlette Surprise (to 300)', 'Clamlette Surprise', [35, 60], [
        S('skill', start, skill=COOK, rank=225, untilq=pre + CLAM, text='Get Cooking to 225 (you also need level 35)'),
        acc(pre, start, 'Accept %s from %s' % (Q[str(pre[0])]['name'], N[str(int(Q[str(pre[0])]['startedBy'][0][0]))]['name'])),
        turn(pre, dirge, 'In Gadgetzan: talk to Dirge Quikcleave'),
        acc(CLAM, dirge, 'Accept Clamlette Surprise'),
        do(CLAM, rocs, 'In Tanaris: get Giant Eggs from the Rocs', objText='Giant Egg',
           tip='Any big bird of the right level drops them too.'),
        do(CLAM, clams, 'In the Swamp of Sorrows: get Zesty Clam Meat from Big-mouth Clams (murlocs and crabs on the east coast)',
           objText='Zesty Clam Meat', tip='Open the clams: the meat is inside.'),
    ] + swiss + [
        turn(CLAM, dirge, 'Bring it all to Dirge Quikcleave: Cooking can go to 300'),
    ], 'classicdb.ch quest 6610; wowpedia Zesty Clam Meat; QuestieDB Forever')


def main():
    out = ['-- Profession quest chapters, written by tools/qdb/profs.py. Do not edit by hand.',
           '-- Only on when chosen (/wf prof <name>, or the chapter picker). Sources per chapter below.',
           'local _, WF = ...', '']
    for ids, why in CHOOSE:
        out.append('WF:AddChoose(%s, %s)' % (lua(ids), lua(why)))
    out.append('')
    ordn = 1100
    for c in CHAPTERS:
        ordn += 1
        out.append('-- %s (%s). Sources: %s' % (c['title'], c['faction'], c['sources']))
        out.append('WF:AddGuide({')
        out.append('    key = %s, faction = %s, pinOnly = true,%s' % (lua(c['key']), lua(c['faction']), ' group = true,' if c['group'] else ''))
        out.append('    prof = %s, profSkill = %d, profWord = %s, questName = %s,' % (lua(c['prof']), c['skill'], lua(c['word']), lua(c['quest'])))
        out.append('    levels = %s, ord = { EK = %d, K = %d },' % (lua(c['levels']), ordn, ordn))
        out.append('    title = %s,' % lua(c['title']))
        out.append('    steps = {')
        for st in c['steps']:
            out.append('        %s,' % step_lua(st))
        out.append('    },')
        out.append('})')
        out.append('')
    path = os.path.join(sys.argv[1], 'Guides', 'Professions.lua')
    open(path, 'w').write('\n'.join(out) + '\n')
    print('wrote %s: %d chapters' % (path, len(CHAPTERS)))


if __name__ == '__main__':
    main()
