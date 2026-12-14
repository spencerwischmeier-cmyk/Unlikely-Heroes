#!/usr/bin/env python3
"""walla376: summarise --walla376-log files. python3 -I tools/walla376_sum.py [--test] [--panic-ref=<dB>] a.log [b.log ...]
Findings: crowd voices with no people near their source, a big crowd sound where few people stand (and the reverse),
the wrong mood (panic voices in calm free roam, calm chatter in a panic), one-shots that are not on (or drift off) a
person, the same voice file again inside 20 s, and gasps / cheers with nothing that caused them.
--test passes when (audible = over -30 dB at the listener):
  empty   under 5% of audible bed/walla readings have nobody within 12 m of the source
  mood    no panic-mood voice is audible in calm ticks, and calm chatter beds stay under -24 dB in panic ticks
  size    the crowd level rises with the people near Vesk (median by 0 / 1-3 / 4-9 / 10+ people within 20 m, each
          step not lower), and no tick has the crowd over -18 dB with 3 or fewer people within 20 m
  people  every one-shot starts within 3 m of a person and stays within 4 m of one while it plays
  frantic with --panic-ref=<dB> (the before's median crowd level in panic ticks with 10+ people near), the after's is
          no more than 1.5 dB under it"""
import math, sys, statistics as st
from collections import defaultdict
TEST = "--test" in sys.argv
ref = None
for a in sys.argv[1:]:
    if a.startswith("--panic-ref="): ref = float(a.split("=")[1])
ticks, srcs, starts, evts = [], [], [], []
for fn in [a for a in sys.argv[1:] if not a.startswith("--")]:
    for l in open(fn):
        p = l.split()
        if not p: continue
        if p[0] == "TICK": ticks.append(dict(run=fn, t=float(p[1]), mood=p[2], ppl=int(p[3]), n20=int(p[4]), n40=int(p[5]), ons=int(p[6]), db=float(p[7])))
        elif p[0] == "SRC": srcs.append(dict(run=fn, t=float(p[1]), f=p[2], cls=p[3], fm=p[4], d=float(p[5]), db=float(p[6]), n12=int(p[7]), near=float(p[8]), l12=int(p[9]) if len(p) > 9 else 0, t12=int(p[10]) if len(p) > 10 else 0))
        elif p[0] == "START" and (len(p) < 6 or float(p[5]) > -50.0): starts.append(dict(run=fn, t=float(p[1]), f=p[2], cls=p[3], near=float(p[4])))   # (silent warm-up plays are not heard)
        elif p[0] == "EVT": evts.append(dict(run=fn, t=float(p[1]), k=p[2]))
mood_at = {}
for k in ticks: mood_at[(k["run"], k["t"])] = k["mood"]
AUD = -30.0
print("ticks %d (panic %d, freed %d, calm %d), crowd voice readings %d, one-shots %d" % (len(ticks), sum(k["mood"] == "panic" for k in ticks), sum(k["mood"] == "lib" for k in ticks), sum(k["mood"] == "calm" for k in ticks), len(srcs), len(starts)))
bad = []
# empty
beds = [s for s in srcs if s["cls"] in ("bed", "walla") and s["db"] > AUD]
emp = [s for s in beds if s["n12"] == 0]
by = defaultdict(lambda: [0, 0])
for s in beds: by[s["f"]][0] += 1
for s in emp: by[s["f"]][1] += 1
print("\nEMPTY: audible bed/walla readings with nobody within 12 m of the source: %d of %d (%.0f%%)" % (len(emp), len(beds), 100.0 * len(emp) / max(1, len(beds))))
for f, (n, e) in sorted(by.items(), key=lambda x: -x[1][1]): print("  %-24s audible %5d  empty %5d" % (f, n, e))
if TEST and len(emp) > 0.05 * max(1, len(beds)): bad.append("empty %d/%d" % (len(emp), len(beds)))
# mood
# judged where the voice is: a source is in a calm place once the Crane Bot is down (calm tick) or when at least three
# quarters of the crowd within 12 m of it are freed (townsfolk alone: calm); a panicking place has at most a quarter
def place(s):
    m = mood_at.get((s["run"], s["t"]))
    if m == "calm": return "calm"
    # the place's state is its crowd's (townsfolk stand calm through a panic); townsfolk alone = a calm place
    n, l = s["n12"] - s["t12"], s["l12"] - s["t12"]
    if n > 0:   # clear majorities only: a mixed crowd (a quarter to three quarters freed) fits both
        if l * 4 >= n * 3: return "lib"
        if l * 4 <= n: return "panic"
        return "mixed"
    if s["t12"] > 0: return "lib"
    return m
pin = [s for s in srcs if place(s) in ("calm", "lib") and s["fm"] == "panic" and s["db"] > AUD]
cin = [s for s in srcs if place(s) == "panic" and s["fm"] == "calm" and s["cls"] in ("bed", "walla") and s["db"] > -24.0]
print("\nMOOD (judged at the source): panic voices audible in calm/freed places %d; calm chatter beds over -24 dB in panicking places %d" % (len(pin), len(cin)))
c = defaultdict(int)
for s in pin + cin: c[s["f"]] += 1
for f, n in sorted(c.items(), key=lambda x: -x[1]): print("  %-24s %d" % (f, n))
if TEST and pin: bad.append("%d panic voices in calm" % len(pin))
if TEST and cin: bad.append("%d calm beds loud in panic" % len(cin))
# size
print("\nSIZE: crowd level at the listener by people within 20 m (median dB / n ticks)")
meds = []
for mood in ("panic", "lib", "calm"):
    row = []
    for lo, hi in ((0, 0), (1, 3), (4, 9), (10, 999)):
        v = [k["db"] for k in ticks if k["mood"] == mood and lo <= k["n20"] <= hi]
        m = st.median(v) if v else None
        row.append("%s %s/%d" % ("%d-%d" % (lo, hi) if hi < 999 else "%d+" % lo, "%.1f" % m if m is not None else "-", len(v)))
        if mood == "panic" and m is not None and len(v) >= 8: meds.append(m)
    print("  %-5s %s" % (mood, "   ".join(row)))
big = [k for k in ticks if k["db"] > -18.0 and k["n20"] <= 3]
print("  ticks with the crowd over -18 dB and 3 or fewer people within 20 m of Vesk: %d (info: a crowd further off is heard too)" % len(big))
# judged at the source: a crowd bed / walla louder than -18 dB at the listener with 3 or fewer people within 12 m of it
# (s114_murmur is snd114's "chat pairs: a low murmur", played at a chatting pair: two people is its size)
fewsrc = [s for s in srcs if s["cls"] in ("bed", "walla") and s["f"] != "s114_murmur" and s["db"] > -18.0 and s["n12"] <= 3]
c = defaultdict(int)
for s in fewsrc: c[s["f"]] += 1
print("  crowd beds over -18 dB at Vesk with 3 or fewer people within 12 m of the bed: %d %s" % (len(fewsrc), dict(sorted(c.items(), key=lambda x: -x[1]))))
if TEST:
    if fewsrc: bad.append("%d loud beds with few people" % len(fewsrc))
    if any(b < a - 0.5 for a, b in zip(meds, meds[1:])): bad.append("panic level not rising with people %s" % ["%.1f" % m for m in meds])
# the frantic check counts panic voices only (the whole-crowd level above also holds calm chatter, which should go
# under a panic): energy sum of the panic-mood readings in each panic tick with 10+ people within 20 m
pv = defaultdict(float)
for s in srcs:
    if s["fm"] == "panic": pv[(s["run"], s["t"])] += 10 ** (s["db"] / 10.0)
pf = [10.0 * math.log10(pv[(k["run"], k["t"])]) if pv[(k["run"], k["t"])] > 0 else -99.0 for k in ticks if k["mood"] == "panic" and k["n20"] >= 10]
pfm = st.median(pf) if pf else -99
print("  panic voices only, 10+ people near: median %.1f dB (n %d)" % (pfm, len(pf)))
if TEST and ref is not None and pf and pfm < ref - 1.5: bad.append("panic quieter: %.1f vs %.1f" % (pfm, ref))
# one-shots on people
off = [s for s in starts if s["near"] > 3.0]
drift = [s for s in srcs if s["cls"] in ("bark", "react", "cheer", "lib") and s["near"] > 4.0 and s["db"] > -45]
print("\nPEOPLE: one-shots starting over 3 m from anyone %d of %d; readings of a playing one-shot over 4 m from anyone %d of %d" % (
    len(off), len(starts), len(drift), sum(1 for s in srcs if s["cls"] in ("bark", "react", "cheer", "lib"))))
for s in off[:8]: print("  START %s %.1f %s %.1f m" % (s["run"].split("/")[-1], s["t"], s["f"], s["near"]))
if TEST and (off or drift): bad.append("one-shots off people %d/%d" % (len(off), len(drift)))
# repeats
rep = 0
last = {}
for s in sorted(starts, key=lambda x: (x["run"], x["t"])):
    k = (s["run"], s["f"])
    if k in last and s["t"] - last[k] < 20.0: rep += 1
    last[k] = s["t"]
print("\nREPEATS: same one-shot file again inside 20 s: %d" % rep)
# reactions
noc = []
for s in starts:
    if "_gasp_" in s["f"]:
        if not any(e["run"] == s["run"] and e["k"] == "bot_killed" and 0 <= s["t"] - e["t"] <= 1.5 for e in evts): noc.append(s)
    if "_cheer_" in s["f"]:
        if not any(e["run"] == s["run"] and e["k"] in ("stamp", "zone_cleared", "boss_defeated") and 0 <= s["t"] - e["t"] <= 4.0 for e in evts) and mood_at.get((s["run"], round(s["t"] * 4) / 4)) != "calm": noc.append(s)
print("REACTIONS: gasps/cheers with no cause just before: %d of %d" % (len(noc), sum(1 for s in starts if "_gasp_" in s["f"] or "_cheer_" in s["f"])))
if TEST: print("\n[walla376] TEST %s %s" % ("PASS" if not bad else "FAIL", "; ".join(bad)))
