#!/usr/bin/env python3
"""foes495_sum.py <dir> [<dir>...]: pools foes495 logs (and the [balance] lines of the .out next to them) by the tag in
<zone>_<mode><n>.log, e.g. plaza_on3.log. Prints difficulty per fight and behaviour per mode."""
import sys, glob, os, re, statistics as S
runs = {}
for d in sys.argv[1:]:
    for p in sorted(glob.glob(os.path.join(d, "*.log"))):
        m = re.match(r"(.+)_([a-z]+)(\d+)\.log$", os.path.basename(p))
        if not m: continue
        z, mode, _ = m.groups()
        s = {}
        for ln in open(p):
            if ln.startswith("SUM "):
                _, k, v = ln.split(); s[k] = float(v)
        o = open(p[:-4] + ".out", errors="replace").read()
        b = re.findall(r"result (.+?) fight_t ([\d.]+) dmg (\d+) downs (\d+) hits (\d+)", o)
        if not b or not s: print("no result:", p); continue
        runs.setdefault(mode, {}).setdefault(z, []).append((s, float(b[-1][1]), int(b[-1][2]), int(b[-1][3]), "cleared" in b[-1][0], o.count("SCRIPT ERROR")))
modes = sorted(runs, key=lambda m: m == "on")
print("| fight | mode | runs | cleared | time s | damage mean (median) | KOs | script errors |\n|---|---|---|---|---|---|---|---|")
zs = sorted({z for m in runs.values() for z in m})
for z in zs + ["ALL"]:
    for m in modes:
        r = [x for zz in (zs if z == "ALL" else [z]) for x in runs[m].get(zz, [])]
        if r: print(f"| {z} | {m} | {len(r)} | {sum(x[4] for x in r)} | {S.mean(x[1] for x in r):.1f} | {S.mean(x[2] for x in r):.2f} ({S.median(x[2] for x in r)}) | {sum(x[3] for x in r)} | {sum(x[5] for x in r)} |")
def pct(a, b): return f"{100*a/b:.0f}%" if b else "-"
print("\n| what | " + " | ".join(modes) + " |\n|---|" + "---|" * len(modes))
T = {m: {} for m in modes}
for m in modes:
    for z in runs[m]:
        for r in runs[m][z]:
            for k, v in r[0].items(): T[m][k] = T[m].get(k, 0) + v
def row(n, fn): print(f"| {n} | " + " | ".join(fn(lambda k, t=T[m]: t.get(k, 0.0)) for m in modes) + " |")
row("roller: waiting s, standing still", lambda g: f"{g('t_prowl'):.0f} s, {pct(g('still_prowl'), g('t_prowl'))}")
row("roller: waiting in step with another", lambda g: pct(g('prowl_instep'), g('t_prowl')))
row("rushes", lambda g: f"{g('rush'):.0f}")
row("rushes that never head 25+ deg off Vesk", lambda g: pct(g('rush_straight'), g('rush_n')))
row("rush mean heading off Vesk, deg", lambda g: f"{g('rush_off')/max(1,g('rush_n')):.0f}")
row("rush mean length s", lambda g: f"{g('rush_secs')/max(1,g('rush')):.2f}")
row("rushes that reach the fuse / given up", lambda g: f"{pct(g('rush_fuse'), g('rush'))} / {pct(g('rush_drop'), g('rush'))}")
row("rushes from the same side as the last (< 40 deg)", lambda g: pct(g('rush_sameside'), g('rush_da_n')))
row("hornet bolts", lambda g: f"{g('hshot'):.0f}")
row("hornet bolts aimed while hovering (< 1 m)", lambda g: pct(g('hshot_still'), g('hshot')))
row("hornet bolts from the last spot (< 2.5 m)", lambda g: pct(g('hshot_samespot'), g('hshot_re')))
row("rivets, into cover", lambda g: f"{g('rivet'):.0f}, {pct(g('rivet_blocked'), g('rivet'))}")
row("rivets fired standing still", lambda g: pct(g('rivet_still'), g('rivet')))
for s in ["march", "build", "hold", "charge"]:
    row(f"crew {s}: s with all three, in one straight line", lambda g: f"{g('crew3_'+s):.0f} s, {pct(g('crew3_line_'+s), g('crew3_'+s))}")
row("crew member s in hold, standing still", lambda g: (lambda ks: f"{sum(g('t_'+k) for k in ks):.0f} s, {pct(sum(g('still_'+k) for k in ks), sum(g('t_'+k) for k in ks))}")([k[2:] for t in T.values() for k in t if k.startswith('t_crew_hold')] and sorted({k[2:] for t in T.values() for k in t if k.startswith('t_crew_hold')})))
row("3+ ground bots all moving alike", lambda g: f"{pct(g('grp_same'), g('grp'))} of {g('grp'):.0f} s")
row("kinds of movement at once (3+ bots)", lambda g: f"{g('grp_kinds')/max(1,g('grp')):.2f}")
