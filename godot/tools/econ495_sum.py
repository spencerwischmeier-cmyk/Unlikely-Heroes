#!/usr/bin/env python3
"""econ495: shops through level 1 the way a player can: only when the route passes a kiosk.
  python3 tools/econ495_sum.py <econ-audit log> [relaxed|normal|spicy]
Reads the per-zone income rows of `--econ-audit`, then visits the Dock Plaza kiosk (on arrival, after the plaza fight, on the
way back from the piers to the lantern bridge) and the Crane Yard kiosk (on arrival, after the gate fight, after Container Row)
and once more after the Crane Bot. Buyers: `shelf` takes the first thing on the shelf it can pay for (what most players do),
`saver` the dearest. `old` = --no-econ495 (stock order, MK II on Spicy, gifts at 700 / 1,300), `new` = the econ495 shelf."""
import re, sys
P = dict(scatter_bloom=500, thump_lobber=1000, seeker_hive=1500, hull_plate=800, spring_coil=600, glide_fins=700, ammo_pouch=850,
         spark_wrench=1100, scrap_magnet=900, torque_grip=700, heavy_head=1000, ratchet_handle=1300, hull_plate_2=1500)
WEAPONS = ('scatter_bloom', 'thump_lobber', 'seeker_hive')
AFTER = dict(glide_fins='turbines', ammo_pouch='turbines', heavy_head='turbines', spark_wrench='mast', scrap_magnet='mast',
             ratchet_handle='mast', hull_plate_2='mast', fund_fireworks='mast', fund_statue='mast')
NEEDS = dict(ratchet_handle='torque_grip', hull_plate_2='hull_plate')
GIFTS = dict(old=dict(fund_fireworks=700, fund_statue=1300), new=dict(fund_fireworks=250, fund_statue=600))
K = [['scatter_bloom', 'thump_lobber', 'hull_plate', 'spring_coil', 'torque_grip', 'glide_fins', 'ammo_pouch', 'heavy_head'],
     ['seeker_hive', 'spark_wrench', 'scrap_magnet', 'hull_plate_2', 'ratchet_handle', 'heavy_head', 'torque_grip', 'hull_plate', 'ammo_pouch']]
VISITS = [('plaza, arriving', 'dodger_launch', 0), ('plaza, after the fight', 'plaza', 0), ('plaza, back from the piers', 'sp_lift', 0),
          ('yard, arriving', 'mast', 1), ('yard, after the gate', 'yard_gate', 1), ('yard, after the Row', 'yard_row', 1), ('after the Crane Bot', 'yard', 1)]

rows = []
for l in open(sys.argv[1], errors='ignore'):
    m = re.match(r'\[econ\] \| (\d+) \| (\w+) \|.*\| (\d+) \| (\d+) \|$', l.strip())
    if m: rows.append((m[2], int(m[3]), int(m[4])))
zi = {z: i for i, (z, _, _) in enumerate(rows)}
diff = sys.argv[2] if len(sys.argv) > 2 else 'normal'
mult = dict(relaxed=.8, normal=1, spicy=1.25)[diff]

def run(cum, mode, buyer):
    price = lambda i: P[i] if i in WEAPONS else int(round((P.get(i) or GIFTS[mode][i]) * mult / 10)) * 10
    own, spent, waste, log, boss = [], 0, 0, [], None
    for name, zone, k in VISITS:
        if zone == 'yard': boss = (list(own), spent, cum[zi['yard_row']] - spent, waste)
        done = zi[zone]; got = []
        while True:
            can = [i for i in K[k] + list(GIFTS[mode]) if i not in own and price(i) <= cum[done] - spent
                   and (i not in AFTER or zi[AFTER[i]] <= done) and (i not in NEEDS or NEEDS[i] in own)
                   and not (mode == 'new' and diff == 'spicy' and i == 'hull_plate_2')]
            if not can: break
            if mode == 'new':
                can.sort(key=lambda i: (i in GIFTS['new'], i == 'ammo_pouch' and not set(own) & set(WEAPONS), i not in WEAPONS, price(i)))
            if buyer == 'saver': can.sort(key=lambda i: (i in GIFTS['new'], -price(i)))
            i = can[0]; own.append(i); got.append(i); spent += price(i)
            if diff == 'spicy' and i == 'hull_plate_2': waste += price(i)
        log.append('%s [%d]: %s' % (name, cum[done], ', '.join(got) or '-'))
    return boss, own, cum[zi['yard']] - spent, log

for who in ('story path', 'average explorer', 'thorough'):
    cum = [dict(zip(('story path', 'thorough'), r[1:])).get(who, (r[1] + r[2]) // 2) for r in rows]
    for buyer in ('shelf', 'saver'):
        for mode in ('old', 'new'):
            (bo, bs, bl, w), own, left, log = run(cum, mode, buyer)
            power = [i for i in bo if i in P]
            pw = sum(P[i] if i in WEAPONS else round(P[i] * mult) for i in power) - w
            print('%-16s %-5s %s | at the boss: %2d/13 parts, %5d on power, %4d wasted, %d gifts, %4d in hand | end: %2d parts, %d gifts, %4d left; missing %s' % (
                who, buyer, mode, len(power), pw, w, len(bo) - len(power), bl, len([i for i in own if i in P]), len([i for i in own if i not in P]), left,
                ', '.join(i for i in P if i not in own) or 'nothing'))
            if '-v' in sys.argv: print('    ' + '\n    '.join(log))
