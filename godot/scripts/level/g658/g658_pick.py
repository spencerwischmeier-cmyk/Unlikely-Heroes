#!/usr/bin/env python3
"""g658: from the census (`--g658-probe=<file>`) pick the lamps that glow but have no light and no painted pool near them, join lamps
hanging together, and print the table for g658.gd.   g658_pick.py <file>"""
import sys
from g658_census import *
G, L, P = load(sys.argv[1])
KINDS = ('_lampbulb', 'Swing', 'Look46', 'L64_26', 'MarketTerrace', 'MarketBuildUpKit', 'TerraceLook', 'rt_lamp_twin', 'rt_garden_lamp',
         'Dress', 'RoofGardens', 'MastEast', 'SideJobs')
lit = np.array([l[1] for l in L if l[2] > .05])
pools = np.array([p[1] for p in P if 'Sky' not in p[0]])
picks = []
for r in lamps(G):
    at, col, size = r['at'], r['col'], r['size'].max()
    top = r['path'].count('/') == 0 and .2 <= size <= .5      # the plaza's and the bridges' own lamps
    if not top and not any(k in r['path'] for k in KINDS): continue
    if col[0] <= col[2] or col.sum() < 1.8 or not .15 <= size <= .75 or at[1] < -.5: continue
    if col[1] > col[0] or col[2] / col[0] < .195: continue      # (flowers and paper, not lamps)
    if np.sqrt(((lit - at) ** 2).sum(1)).min() < 2.2: continue
    d = pools - at
    if ((np.hypot(d[:, 0], d[:, 2]) < 1.8) & (d[:, 1] < 0) & (d[:, 1] > -7)).any(): continue
    picks.append((at, col / col[0]))
out = []
while picks:                                                     # the lamp with most others round it first
    n = [sum(np.abs(q[0] - p[0]).max() < 1.5 for q in picks) for p in picks]
    c = picks[int(np.argmax(n))]
    g = [q for q in picks if np.abs(q[0] - c[0]).max() < 1.5]
    picks = [q for q in picks if not any(q is x for x in g)]
    out.append((np.mean([q[0] for q in g], 0), np.mean([q[1] for q in g], 0), len(g)))
out.sort(key=lambda e: (round(e[0][0] / 20), e[0][2]))
for at, col, n in out: print('\t[%.2f, %.2f, %.2f, %.2f, %.2f, %d],' % (*at, col[1], col[2], n))
print(len(out), file=sys.stderr)
