#!/usr/bin/env python3
# vidle441 probe summary: tools/vidle441_sum.py <off.log> <on.log> (the [vidle441] rows of two --vidle441-probe runs), per case group.
import sys,statistics as st
def rd(f):
    rows={}
    for l in open(f):
        if not l.startswith('[vidle441] ') : continue
        p=l[11:].rstrip('\n').split('\t')
        if len(p)<11 or p[0]=='case': continue
        rows[p[0]]=p
    return rows
a=rd(sys.argv[1]); b=rd(sys.argv[2])
def num(x):
    try: return float(x.rstrip('%'))
    except: return None
groups={}
for k in a:
    if k not in b: continue
    g=k.split('_')[0]
    groups.setdefault(g,[]).append(k)
import re
for g,ks in groups.items():
    def agg(rows,i): 
        v=[num(rows[k][i]) for k in ks if num(rows[k][i]) is not None]; return st.mean(v) if v else float('nan')
    def ex(rows,pat):
        v=[]
        for k in ks:
            m=re.search(pat,rows[k][10])
            if m: v.append(float(m.group(1)))
        return (st.mean(v),min(v),max(v)) if v else None
    print(f"{g} n={len(ks)}")
    print(f"  first_var off {agg(a,2):.1f} on {agg(b,2):.1f}; head deg/s {agg(a,3):.1f}->{agg(b,3):.1f}; chest mm/s {agg(a,4):.1f}->{agg(b,4):.1f}; turned {agg(a,5):.0f}%->{agg(b,5):.0f}%; footdiff {agg(a,8):.3f}->{agg(b,8):.3f}")
    print("  vars", ex(a,r'vars (\d+)'), '->', ex(b,r'vars (\d+)'), ' longest still', ex(a,r'still ([\d.]+)'), '->', ex(b,r'still ([\d.]+)'))
    if g=='talk': print('  dodger best', ex(a,r'best (\d+)'), '->', ex(b,r'best (\d+)'))
    if g=='aim': print('  aim err', ex(a,r'err ([\d.]+)'), '->', ex(b,r'err ([\d.]+)'))
