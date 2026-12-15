#!/usr/bin/env python3
"""gunpose417: per-case medians from one or more --gunpose417-probe TSVs, side by side.

Usage: tools/gunpose417_sum.py off.tsv on.tsv
Per file: gap (cm, gun to gauntlet), clip (cm, gun inside the suit), aim (deg, barrel vs shot line,
median/p90 while firing), pop (cm, max gun jump against the hand in one tick); then clip frames > 1.5 cm."""
import csv,statistics as st,sys
def load(f):
    d={}
    for r in csv.DictReader(open(f),delimiter='\t'): d.setdefault(r['case'],[]).append(r)
    return d
fs=[load(f) for f in sys.argv[1:]]
print("case".ljust(13), " | ".join("gap clip aim(med/p90) pop" for f in fs))
for c in fs[0]:
    out=[]
    for d in fs:
        rs=d.get(c,[])
        if not rs: out.append('-'); continue
        g=st.median(float(r['gap_cm']) for r in rs); cl=st.median(float(r['clip_cm']) for r in rs)
        a=sorted(float(r['aim_deg']) for r in rs if float(r['aim_deg'])>=0)
        am=f'{st.median(a):.1f}/{a[int(len(a)*.9)]:.1f}' if a else '-'
        p=max(float(r['pop_cm']) for r in rs)
        out.append(f'{g:4.1f} {cl:4.1f} {am:>10} {p:5.1f}')
    print(c.ljust(13),' | '.join(out))
for i, d in enumerate(fs):
    print(sys.argv[1 + i], "clip frames > 1.5 cm:", sum(1 for rs in d.values() for r in rs if float(r["clip_cm"]) > 1.5))
