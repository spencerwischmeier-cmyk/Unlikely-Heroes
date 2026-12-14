#!/usr/bin/env python3
"""flinch403: summarise --flinch403-log TSVs (pooled). usage: flinch403_sum.py a.tsv ..."""
import sys, statistics as st, collections
R = []
for f in sys.argv[1:]:
    for L in open(f, errors="ignore"):
        p = L.rstrip("\n").split("\t")
        if len(p) < 18 or p[0] == "kind": continue
        R.append(dict(kind=p[0], src=p[3] or "?", amt=float(p[4]), tier=int(p[5]), kill=p[6] == "kill", onset=int(p[7]), a=float(p[8]),
                      cm=float(p[9]), sq=float(p[10]), snap=float(p[11]), rev=float(p[12]), off=float(p[13]), body=p[14], tell=p[15], rep=p[16], gap=float(p[17])))
def med(v): return st.median(v) if v else float("nan")
def pc(n, d): return "%d%%" % round(100 * n / d) if d else "-"
print("kind\ttier\tn\tno_react\tonset>2ticks\tturn_med\tshift_cm_med\tsquash_med\tsnap_med\tsnap>15deg\toff>0.25m")
by = collections.defaultdict(list)
for r in R:
    if not r["kill"]: by[(r["kind"], r["tier"])].append(r)
for k in sorted(by):
    v = by[k]
    nr = [r for r in v if r["onset"] < 0]
    print("%s\t%d\t%d\t%s\t%s\t%.1f\t%.1f\t%.0f\t%.1f\t%s\t%s" % (k[0], k[1], len(v), pc(len(nr), len(v)), pc(sum(1 for r in v if r["onset"] > 2), len(v)),
          med([r["a"] for r in v]), med([r["cm"] for r in v]), med([r["sq"] for r in v]), med([r["snap"] for r in v]), pc(sum(1 for r in v if r["snap"] > 15), len(v)),
          pc(sum(1 for r in v if r["off"] > 0.25), len(v))))
print("\nrepeats (same tier, same bot, < 2.5 s): kind\tn\tsame\tquick(<0.2s) n\tquick no-react\tquick rev/s med")
rk = collections.defaultdict(list)
for r in R:
    if r["rep"]: rk[r["kind"]].append(r)
for k in sorted(rk):
    v = rk[k]; q = [r for r in v if r["gap"] < 0.2]
    print("%s\t%d\t%s\t%d\t%s\t%.1f" % (k, len(v), pc(sum(1 for r in v if r["rep"] == "same"), len(v)), len(q), pc(sum(1 for r in q if r["onset"] < 0), len(q)), med([r["rev"] for r in q])))
print("\nbody after the knock: kind\tn\twall\tedge\tinside")
bk = collections.defaultdict(list)
for r in R:
    if not r["kill"]: bk[r["kind"]].append(r)
for k in sorted(bk):
    v = bk[k]; c = collections.Counter(r["body"] for r in v)
    print("%s\t%d\t%d\t%d\t%d" % (k, len(v), c["wall"], c["edge"], c["inside"]))
print("\ntells hit: phase:fate count")
c = collections.Counter("%s %s" % (r["kind"], r["tell"]) for r in R if r["tell"])
for k, n in sorted(c.items()): print("%s\t%d" % (k, n))
print("\nsources:", dict(collections.Counter(r["src"] for r in R)))
