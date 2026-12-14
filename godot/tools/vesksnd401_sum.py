#!/usr/bin/env python3
"""vesksnd401: summarise --vesksnd401-log TSVs. usage: vesksnd401_sum.py a.tsv [b.tsv ...]  (all pooled)"""
import sys, statistics as st, re, collections
rows = []; acts = collections.Counter(); gaps = collections.Counter(); gapf = collections.Counter(); cut = [0, 0]; runs = []
for f in sys.argv[1:]:
    for L in open(f, errors="ignore"):
        p = L.rstrip("\n").split("\t")
        if p[0] == "SND" and len(p) >= 17 and p[5] == "2d": rows.append(p)
        m = re.match(r"ACTION (\w+) n (\d+) gap (\d+) gap_in_fight (\d+)", L)
        if m: acts[m[1]] += int(m[2]); gaps[m[1]] += int(m[3]); gapf[m[1]] += int(m[4])
        m = re.match(r"CUT swings_cancelled (\d+) whoosh_still_ringing (\d+)", L)
        if m: cut[0] += int(m[1]); cut[1] += int(m[2])
        m = re.match(r"STEPRUN n (\d+) mean ([\d.]+) cv ([\d.]+)", L)
        if m: runs.append((int(m[1]), float(m[3])))
def med(a): return st.median(a) if a else float("nan")
def pct(a, f): return "%d%%" % round(100 * sum(1 for x in a if f(x)) / len(a)) if a else "-"
by = collections.defaultdict(list)
for p in rows: by["step:" + p[12] if p[3].startswith("step_") else p[3]].append(p)
print("key\tn\tlevel_med\tcalm_margin_med\tfight_margin_med\tcalm_poke(>+6)\tfight_lost(<-12)\tsame_file_in_row\tpan_med")
for k in sorted(by):
    R = by[k]; lv = [float(p[6]) for p in R]
    cm = [float(p[9]) for p in R if p[10] == "calm"]; fm = [float(p[9]) for p in R if p[10] == "fight"]
    files = set(p[4] for p in R); rep = sum(1 for p in R if p[13].startswith("same")) if len(files) > 1 else "single file"
    print("%s\t%d\t%.1f\t%.1f\t%.1f\t%s\t%s\t%s\t%.2f" % (k, len(R), med(lv), med(cm), med(fm), pct(cm, lambda x: x > 6), pct(fm, lambda x: x < -12), rep, med([float(p[11]) for p in R])))
# per-file spread inside a key (level minus that play's own volume is not logged, so use level per file at equal call dB: steps only)
print("\nper-file level inside a key (median), spread = max - min")
for k in sorted(by):
    fl = collections.defaultdict(list)
    for p in by[k]: fl[p[4]].append(float(p[6]))
    if len(fl) > 1:
        m = {f: med(v) for f, v in fl.items()}
        print("%s\tspread %.1f dB\t%s" % (k, max(m.values()) - min(m.values()), " ".join("%s:%.1f" % (f.split("_")[-1], v) for f, v in sorted(m.items()))))
print("\naction\tn\tgap\tgap_in_fight")
for a in sorted(acts): print("%s\t%d\t%d\t%d" % (a, acts[a], gaps[a], gapf[a]))
print("\nswings cancelled %d, whoosh still ringing %d" % tuple(cut))
if runs: print("steady-run step cadence cv (weighted) %.3f over %d steps" % (sum(n * c for n, c in runs) / sum(n for n, c in runs), sum(n for n, c in runs)))
