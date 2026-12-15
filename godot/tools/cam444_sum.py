#!/usr/bin/env python3
"""cam444_sum.py <tsv>... : sum cam444_log runs, grouped by file-name tag (zone + on/off, the trailing rep number dropped).
Prints per group: samples, blocked (>=1/4 of the picture scenery at the lens), partly blocked (>=1/8), mean near-cell share,
sky-only frames, Vesk off the picture while pitched up >15 deg, and the top blocker names."""
import sys, re, collections
g = collections.defaultdict(lambda: collections.Counter())
names = collections.defaultdict(collections.Counter)
for p in sys.argv[1:]:
    key = re.sub(r'\d+\.tsv$', '', p.split('/')[-1])
    for line in open(p):
        if line.startswith('SUM samples'):
            w = line.split()
            g[key]['runs'] += 1; g[key]['n'] += int(w[2]); g[key]['blocked'] += int(w[4]); g[key]['sky'] += int(w[7])
        elif line.startswith('SUM near_cells'):
            w = line.split()
            g[key]['cellw'] += float(w[2]) * 1e6; g[key]['part'] += int(w[4]); g[key]['up'] += int(w[7]); g[key]['upoff'] += int(w[9]); g[key]['skyish'] += int(w[12]) if len(w) > 12 else 0
        elif line.startswith('SUM blocker'):
            w = line.split(' ', 3); names[key][re.sub(r'@-?\d+', '@', w[3].strip())[:90]] += int(w[2])
for k in sorted(g):
    c = g[k]; n = max(c['n'], 1)
    print(f"{k:24s} runs {c['runs']} samples {c['n']} blocked {c['blocked']} ({c['blocked']/n:.3f}) part {c['part']} ({c['part']/n:.3f}) "
          f"near_cells {c['cellw']/1e6/max(c['runs'],1):.4f} sky {c['sky']} up {c['up']} vesk_off_up {c['upoff']} ({c['upoff']/max(c['up'],1):.3f}) sky_no_vesk {c['skyish']} ({c['skyish']/n:.3f})")
    for nm, v in names[k].most_common(5): print(f"    {v:3d} {nm}")
