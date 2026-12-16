#!/usr/bin/env python3
"""Summarise fightbeat411 timelines: python3 tools/fightbeat411_sum.py run.tsv [...]
Per fight (story fight / boss / activate zones from zone_in to zone_clear; skirmishes from combat on to the SKIRMISH stamp)
prints the start beat (s after zone_in) and the end beat (s after the last kill)."""
import sys
def load(p):
    ev = []
    for ln in open(p):
        f = ln.rstrip('\n').split('\t')
        if f[0] == 'EV': ev.append((float(f[1]), f[3], f[4] if len(f) > 4 else ''))
    return ev
def first(ev, t0, t1, pred):
    for t, e, d in ev:
        if t0 - 1e-6 <= t <= t1 and pred(e, d): return t
    return None
def fmt(x, t0): return '   -' if x is None else '%5.2f' % (x - t0)
START = [('banner', lambda e, d: e == 'banner' and d != 'off'), ('whoosh', lambda e, d: e == 'sfx' and d == 'area_whoosh'),
         ('line', lambda e, d: e == 'line'), ('hud', lambda e, d: e == 'waves' and d == 'true'), ('boss', lambda e, d: e == 'boss_start'),
         ('near', lambda e, d: e == 'near' and d != '0'), ('seen', lambda e, d: e == 'seen' and d == 'true'),
         ('music', lambda e, d: e == 'music' and (d.startswith('combat') or d.startswith('boss') or d.startswith('chief'))),
         ('alert', lambda e, d: e == 'sting' and d == 'sting_alert'), ('alarm', lambda e, d: e == 'sfx' and d == 'zone_alarm'),
         ('shot', lambda e, d: e == 'shot'), ('hurt', lambda e, d: e == 'hurt')]
END = [('clear', lambda e, d: e == 'zone_clear'), ('s_clear', lambda e, d: e == 'sting' and d in ('sting_clear', 'sting_calm')),
       ('v_sting', lambda e, d: e == 'sfx' and d in ('victory_sting', 'fight_clear')), ('banner', lambda e, d: e == 'banner' and d != 'off'),
       ('stamp', lambda e, d: e == 'stamp' and d == 'true'), ('card', lambda e, d: e == 'card' and d == 'true'),
       ('line', lambda e, d: e == 'line'), ('obj', lambda e, d: e == 'objective'), ('hud_off', lambda e, d: e == 'waves' and d == 'false'),
       ('music', lambda e, d: e == 'music' and not (d.startswith('combat') or d.startswith('boss') or d.startswith('chief'))),
       ('combat0', lambda e, d: e == 'combat' and d == 'false'), ('crowd0', lambda e, d: e == 'crowd' and d == 'false')]
def skirmish(ev):
    # route skirmishes / boss tests: no fight zone; from the combat music beat (or boss_start) to the stamp / boss_down
    out = []
    for t, e, d in ev:
        if e == 'combat' and d == 'true':
            ts = first(ev, t, t + 120, lambda ee, dd: (ee == 'stamp' and dd == 'true') or ee == 'boss_down')
            if ts is None: continue
            kills = [tt for tt, ee, dd in ev if ee == 'kill' and t <= tt <= ts]
            near0 = first(ev, t - 3, t, lambda ee, dd: ee == 'near' and dd != '0')
            out.append((t, ts, kills[-1] if kills else ts, near0))
    return out
for p in sys.argv[1:]:
    ev = load(p)
    if not any(e == 'zone_in' for _, e, _ in ev) or 'sk_' in p:
        for t, ts, tk, n0 in skirmish(ev):
            print('== %s  SKIRMISH beat t=%.1f (bots near %.2f s before)  last kill -> stamp %.2f s' % (p, t, (t - n0) if n0 else float('nan'), ts - tk))
        continue
    zin = [(t, d) for t, e, d in ev if e == 'zone_in' and d.split(':')[-1] in ('fight', 'boss', 'activate', 'relay')]
    print('==', p)
    print('START %-22s' % 'zone' + ' '.join('%6s' % n for n, _ in START) + '   spread(alert,music,hud/boss)')
    for t0, d in zin:
        zid = d.split(':')[0]
        tc = first(ev, t0, 1e9, lambda e, dd: e == 'zone_clear' and dd.startswith(zid + ':'))
        t1 = tc if tc else 1e9
        xs = [first(ev, t0, t1, f) for _, f in START]
        core = [x for (n, _), x in zip(START, xs) if n in ('alert', 'music') and x is not None]
        hb = [x for (n, _), x in zip(START, xs) if n in ('hud', 'boss') and x is not None]
        sp = (max(core + hb[:1]) - min(core + hb[:1])) if core else float('nan')
        print('      %-22s' % d + ' '.join('%6s' % fmt(x, t0) for x in xs) + '   %.2f' % sp)
        if tc is None: continue
        kills = [t for t, e, dd in ev if e == 'kill' and t0 <= t <= tc]
        tk = kills[-1] if kills else tc
        ys = [first(ev, tk, tk + 20, f) for _, f in END]
        after = [(t, e, dd) for t, e, dd in ev if tc < t <= tc + 6 and e in ('shot', 'hurt')]
        nearafter = first(ev, tc + 0.01, tc + 6, lambda e, dd: e == 'near' and dd != '0')
        print('  END %-22s' % zid + ' '.join('%7s' % n for n, _ in END))
        print('      %-22s' % ('last kill t=%.1f' % tk) + ' '.join('%7s' % fmt(y, tk) for y in ys) +
              '   after-clear shots/hurts %d/%d near %s' % (sum(1 for a in after if a[1] == 'shot'), sum(1 for a in after if a[1] == 'hurt'), fmt(nearafter, tc)))
