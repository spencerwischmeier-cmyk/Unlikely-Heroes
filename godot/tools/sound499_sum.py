"""sound499: what is heard under Vesk's feet on every island (--sound499-walk --sound497-log=<f>). python3 tools/sound499_sum.py <f>
Per floor set: runs, steps, steps of another set, runs without a step, the level to the ear per take; then each run that is off."""
import sys, collections, numpy as np, os, contextlib, io
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
path = sys.argv[1]; sys.argv = ['x']
with contextlib.redirect_stdout(io.StringIO()): import sound497_sum as s
runs = []; cur = None
for l in open(path):
    p = l.rstrip('\n').split('\t')
    if p[0] == 'M':
        w = p[2].split()
        cur = {'isl': w[1], 'set': w[2], 'm': float(w[3]), 'st': []} if w[0] == 'walk' else None
        if cur: runs.append(cur)
    elif p[0] == 'S' and cur is not None and p[2].startswith('step_'): cur['st'].append((p[2][5:], p[3], float(p[4])))
print(f'{len(runs)} runs on {len(set(r["isl"] for r in runs))} islands\n{"floor":10s}{"runs":>5s}{"steps":>6s}{"other":>6s}{"silent":>7s}{"takes":>6s}{"A median":>9s}{"take to take":>13s}')
for f in sorted(set(r['set'] for r in runs)):
    R = [r for r in runs if r['set'] == f]; S = [x for r in R for x in r['st']]; own = [x for x in S if x[0] == f]
    T = collections.defaultdict(list)
    for _, c, db in own: T[c].append(s.clip('s497_' + c if c in s.OWN else c)[0] + db)
    m = [np.median(v) for v in T.values()]
    print(f'{f:10s}{len(R):5d}{len(S):6d}{len(S) - len(own):6d}{sum(not r["st"] for r in R):7d}{len(T):6d}{np.median(m) if m else 0:9.1f}{(max(m) - min(m)) if m else 0:13.1f}')
for r in runs:
    o = collections.Counter(x[0] for x in r['st'])
    if not o or set(o) != {r['set']}: print(f'  {r["isl"]} {r["set"]} ({r["m"]:.0f} m): heard {dict(o) or "nothing"}')
