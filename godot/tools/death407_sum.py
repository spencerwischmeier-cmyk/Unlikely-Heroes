#!/usr/bin/env python3
"""Summarise death407 logger TSVs: python3 tools/death407_sum.py a.tsv [b.tsv ...] (one table for all files given)."""
import sys, statistics as st
from collections import defaultdict
rows, groups = [], []
for p in sys.argv[1:]:
    for ln in open(p):
        f = ln.rstrip('\n').split('\t')
        if f[0] == 'DEATH': rows.append(f)
        elif f[0] == 'GROUP': groups.append(f)
def med(a): return st.median(a) if a else float('nan')
def pct(a, k): return 100.0 * sum(1 for x in a if x) / len(a) if a else float('nan')
by = defaultdict(list)
for f in rows:
    kind, sd, mode = f[1], f[3] == '1', f[4]
    key = (kind, 'self' if sd else (mode or 'burst'))
    by[key].append(f)
print(f"{'kind':12s} {'death':9s} {'n':>3s} {'react':>6s} {'read':>6s} {'read>150':>8s} {'burst':>6s} {'eyes_ms':>7s} {'warn_ms':>7s} {'cols':>5s} {'hurt':>5s} {'nosnd':>5s} {'hud':>5s} {'tally':>6s}")
for key in sorted(by):
    a = by[key]
    rd = [int(f[11]) for f in a]
    def th(name):
        out = []
        for f in a:
            v = 0
            for kv in f[13].split(','):
                if kv.startswith(name + ':'): v = int(kv.split(':')[1])
            out.append(v)
        return out
    eyes, warn = th('eyes'), th('warn')
    cols = sum(1 for f in a if f[14] not in ('none', ''))
    hurt = sum(1 for f in a if int(f[15]) >= 0)
    nos = sum(1 for f in a if f[16] == 'none')
    hud = [int(f[18]) for f in a if int(f[18]) >= 0]
    hudmiss = sum(1 for f in a if int(f[18]) < 0)
    tl = [f[19] for f in a if f[19] not in ('-', '')]
    print(f"{key[0]:12s} {key[1]:9s} {len(a):3d} {med([int(f[10]) for f in a]):6.0f} {med(rd):6.0f} {pct([x > 150 for x in rd], 1):7.0f}% {med([int(f[12]) for f in a]):6.0f} {med(eyes):7.0f} {max(warn):7d} {cols:5d} {hurt:5d} {nos:5d} {('%s/%d' % (med(hud), hudmiss)) if hud or hudmiss else '-':>5s} {','.join(sorted(set(tl))) or '-':>6s}")
for g in groups: print(' '.join(g))
