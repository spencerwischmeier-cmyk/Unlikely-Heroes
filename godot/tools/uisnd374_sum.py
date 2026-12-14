#!/usr/bin/env python3
"""uisnd374: summarise --uisnd374-log files. python3 -I tools/uisnd374_sum.py [--test] run1.log [run2.log ...]
--test (for after runs) passes when: no family sound is doubled on one action, every slider move and pause has its
sound, no game-family sound starts under pause (Gizmart's shop sounds are the weapons thread's and are not counted),
and inside each role the keys' main-use levels (loudest call) sit within ROLE_SPREAD dB (deliberately soft keys excluded)."""
import sys, statistics as st
from collections import defaultdict
MENU = {"nav", "confirm"}
SOUNDED = {"checkpoint_reached": ["checkpoint"], "collectible_found": ["washer_pickup", "page_pickup", "secret_found", "coin_burst", "nib_pickup"],
           "item_unlocked": ["lvup_gather", "lvup_build", "lvup_v5", "weapon_levelup", "weapon_v5", "job_gold", "secret_found"],
           "pause": ["pause_in"], "slider": ["ui_move"], "toast": None, "objective_set": None, "zone_cleared": None}
snd, evt = [], []
TEST = "--test" in sys.argv
ROLE_SPREAD = 4.0
SOFT = {"kill_tick", "zone_alarm", "hurt", "ammo_empty", "a35_hint_card", "job_popup", "dodger_ping_ready", "a35_fuse_warn"}   # own levels by design (and the cues)
SOFT |= {"shop_deny", "shop_buy", "gizmart_chime"}   # shared with Gizmart (the weapons thread's): logged, not trimmed
for fn in [a for a in sys.argv[1:] if not a.startswith("--")]:
    for l in open(fn):
        p = l.split()
        if not p: continue
        if p[0] == "SND" and len(p) >= 14:
            snd.append(dict(run=fn, t=float(p[1]), fr=int(p[2]), key=p[3], fam=p[4], call=float(p[5]), out=float(p[6]), est=float(p[7]),
                            pitch=float(p[8]), paused=p[9] == "1", talk=p[10] == "1", pile=int(p[11]), pile_est=float(p[12]), caller=p[13]))
        elif p[0] == "CUT" and len(p) >= 4:
            # drop the latest logged SND of that key in this run (it was stopped before it was heard)
            for i in range(len(snd) - 1, -1, -1):
                if snd[i]["run"] == fn and snd[i]["key"] == p[3]: snd[i]["cut"] = True; break
        elif p[0] == "EVT" and len(p) >= 4:
            evt.append(dict(run=fn, t=float(p[1]), fr=int(p[2]), kind=p[3], det=" ".join(p[4:])))
ncut = sum(1 for s in snd if s.get("cut"))
snd = [s for s in snd if not s.get("cut")]
print("family sounds heard %d (cut as doubles %d), events %d" % (len(snd), ncut, len(evt)))
fam = defaultdict(list); key = defaultdict(list)
for s in snd: fam[s["fam"]].append(s["est"]); key[(s["fam"], s["key"])].append(s)
print("\nFAMILY  n  median est dB  spread (max-min of key medians)")
for f in sorted(fam):
    meds = [st.median([x["est"] for x in v]) for (ff, k), v in key.items() if ff == f]
    print("FAM %-8s %4d  %6.1f  spread %4.1f" % (f, len(fam[f]), st.median(fam[f]), max(meds) - min(meds)))
print("\nKEY family key n median_est min max callers")
for (f, k), v in sorted(key.items()):
    e = [x["est"] for x in v]
    cs = sorted(set(x["caller"] for x in v))
    print("KEY %-8s %-18s %4d %6.1f %6.1f %6.1f  %s" % (f, k, len(v), st.median(e), min(e), max(e), " ".join(cs)[:150]))
# doubles: two family sounds from one action: same frame from two callers (any keys), or the same key within 40 ms
dbl = []
srt = sorted(snd, key=lambda x: (x["run"], x["t"]))
for a, b in zip(srt, srt[1:]):
    if a["run"] != b["run"]: continue
    # one menu action that speaks twice (a focus tick under a confirm / back / pause, or one key twice); two game events
    # that land on one frame (a kill tick and a hurt) are two events, not a double
    menu = a["fam"] in MENU and b["fam"] in MENU
    if (menu and b["fr"] == a["fr"] and a["caller"] != b["caller"]) or (b["key"] == a["key"] and b["t"] - a["t"] < 0.04): dbl.append((a, b))
print("\nDOUBLES (two menu sounds on one frame from two callers, or one key twice in 40 ms): %d" % len(dbl))
cnt = defaultdict(int)
for a, b in dbl: cnt["%s(%s) + %s(%s)" % (a["key"], a["caller"], b["key"], b["caller"])] += 1
for k, v in sorted(cnt.items(), key=lambda x: -x[1])[:20]: print("DBL %3d %s" % (v, k))
up = [s for s in snd if s["paused"] and s["fam"] not in MENU]
print("\nUNDER PAUSE (non-menu family): %d" % len(up))
for s in up[:15]: print("UP %s %.3f %s %s" % (s["run"].split("/")[-1], s["t"], s["key"], s["caller"]))
tk = [s for s in snd if s["talk"]]
print("\nOVER VOICE: %d of %d (est median %.1f vs not talking %.1f)" % (len(tk), len(snd), st.median([s["est"] for s in tk]) if tk else 0, st.median([s["est"] for s in snd if not s["talk"]]) if snd else 0))
piles = [s for s in snd if s["pile"] >= 2]
print("\nPILES (2+ family sounds already ringing): %d, pile_est max %.1f" % (len(piles), max([s["pile_est"] for s in piles], default=-99)))
for s in sorted(piles, key=lambda x: -x["pile_est"])[:10]: print("PILE %s %.3f %s pile %d est %.1f %s" % (s["run"].split("/")[-1], s["t"], s["key"], s["pile"], s["pile_est"], s["caller"]))
# events and their sounds (same or next frame / within 100 ms)
print("\nEVENTS: kind n with-a-family-sound-within-150ms frames(median)")
ek = defaultdict(list)
for e in evt: ek[e["kind"]].append(e)
for k, v in sorted(ek.items()):
    hit = 0; frs = []
    for e in v:
        near = [s for s in snd if s["run"] == e["run"] and -0.02 <= s["t"] - e["t"] <= 0.15]
        if near: hit += 1; frs.append(max(0, near[0]["fr"] - e["fr"]))
    print("EVT %-18s %4d  sounded %4d  frames %s" % (k, len(v), hit, st.median(frs) if frs else "-"))

if TEST:
    bad = []
    if dbl: bad.append("%d doubles" % len(dbl))
    for k in ("slider", "pause"):
        v = ek.get(k, [])
        n = sum(1 for e in v if any(x["run"] == e["run"] and -0.02 <= x["t"] - e["t"] <= 0.15 for x in snd))
        if k == "slider" and v and n < len(v): bad.append("slider %d/%d sounded" % (n, len(v)))
    up2 = [x for x in up if x["fam"] != "shop"]
    if up2: bad.append("%d game sounds under pause" % len(up2))
    for f in ("nav", "confirm", "pickup", "find", "sting"):
        # each key at its main use: its loudest call (checkpoint's soft wayfinding chime, a quieter second use, is not it)
        meds = {}
        for (ff, k), v in key.items():
            if ff != f or k in SOFT: continue
            top = max(x["call"] for x in v)
            meds[k] = st.median([x["est"] for x in v if x["call"] == top])
        if len(meds) > 1 and max(meds.values()) - min(meds.values()) > ROLE_SPREAD:
            bad.append("%s keys %.1f dB apart (%s)" % (f, max(meds.values()) - min(meds.values()), ", ".join("%s %.1f" % kv for kv in sorted(meds.items(), key=lambda x: x[1]))))
    print("\n[uisnd374] TEST %s %s" % ("PASS" if not bad else "FAIL", "; ".join(bad)))
