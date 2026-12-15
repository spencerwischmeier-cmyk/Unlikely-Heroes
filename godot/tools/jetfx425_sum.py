#!/usr/bin/env python3
"""jetfx425: summarise --jetfx425-probe TSVs side by side (e.g. off.tsv on.tsv).

Per case: flame/light pops, the brightest moment (max power), nozzle drift (cm, worst), the closest a lit flame
came to the crosshair (px at 1080p) and its brightness there (dim, 1 = full), the longest flame on screen (px),
the closest a lit flame came to the lens (m; the flames fade out under 1.2 m with the fix), and per move event
whether the jets lit and how fast."""
import csv, sys, collections

def load(fn):
    rows, ev = collections.defaultdict(list), collections.defaultdict(list)
    for r in csv.DictReader(open(fn), delimiter='\t'):
        (ev if r['kind'] == 'event' else rows)[r['case']].append(r)
    return rows, ev

def f(x):
    try: return float(x)
    except ValueError: return -1.0

data = [load(fn) for fn in sys.argv[1:]]
print('case'.ljust(14), ' || '.join('pops  power drift  ret_px  dim@ret len_px lens_m' for _ in data))
for c in data[0][0]:
    out = []
    for rows, _ in data:
        v = rows.get(c, [])
        lit = [r for r in v if f(r['width']) > 0.05]
        pops = sum(1 for r in v if r['kind'] == 'pop')
        dr = max([f(r['drift_cm']) for r in v] + [-1])
        ret = [f(r['reticle_px']) for r in lit if f(r['reticle_px']) >= 0]
        tg = [f(r['target_px']) for r in lit if f(r['target_px']) >= 0]
        ln = max([f(r['len_px']) for r in v] + [0])
        lens = [f(r.get('lens_m') or '-1') for r in lit if f(r.get('lens_m') or '-1') >= 0]
        near = min(lit, key=lambda r: f(r['reticle_px']) if f(r['reticle_px']) >= 0 else 1e9) if lit else None
        dim = f(near.get('dim') or '1') if near and near.get('dim') not in (None, '') else 1.0
        out.append('%4d %6.2f %5.1f %7s %7s %6.0f %6s' % (pops, max([f(r['power']) for r in v] + [0]), dr,
            '%.0f' % min(ret) if ret else '-', '%.2f' % dim if ret else '-', ln, '%.2f' % min(lens) if lens else '-'))
    print(c.ljust(14), ' || '.join(out))
print()
print('events (lit = jets past 0.3 power within 0.6 s; peak power)')
for c in data[0][1]:
    for i, (_, ev) in enumerate(data):
        print(('  ' if i == 0 else '  | ') + c.ljust(14) + ', '.join('%s %s %.2f' % (e['state'], e['note'], f(e['power'])) for e in ev.get(c, [])))
