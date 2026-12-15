#!/usr/bin/env python3
"""vesksnd401: print FILE / SURF tables for scripts/level/vesksnd401/vesksnd401.gd from mix233's rms.json (run from godot/).
FILE: each file of Vesk's variant groups to its group's median active RMS (after Snd.FILE_TRIM), clamp +-6, skip < 0.75 dB.
SURF: each floor set's median (after FILE + Snd.STEP_TRIM) to TARGET. Re-run when a Vesk sound file is added or replaced
(and regenerate rms.json first: python3 ../art/mix233_rms.py audio scripts/level/mix233/rms.json)."""
import json, re, os, statistics as st
d = json.load(open("scripts/level/mix233/rms.json"))
FILE_TRIM = {"melee_swing": 4.0, "step_metal": 5.5, "slam_impact_1": 1.5}   # Snd.FILE_TRIM entries for these groups
STEP_TRIM = {"concrete": 5.0, "tile": 3.5}                                   # Snd.STEP_TRIM
TARGET = {"metal": -14.5, "stone": -15.5, "wood": -15.5, "gravel": -16.5, "concrete": -17.0, "tile": -17.0, "grass": -18.0}
files = set(re.sub(r"\.(ogg|wav|mp3)$", "", f) for f in os.listdir("audio/sfx") if re.search(r"\.(ogg|wav|mp3)$", f))
groups = ["jump", "melee_swing", "melee_hit", "slam_impact", "blaster"] + ["step_" + s for s in TARGET]
out = {}; surf = {}
for k in groups:
    g = [f for f in files if f == k or re.match(rf"{k}_\d+$", f)]
    v = {f: d[f][0] + FILE_TRIM.get(f, 0) for f in g if f in d}
    if len(v) < 2: continue
    m = st.median(v.values())
    for f, x in v.items():
        t = max(-6.0, min(6.0, m - x))
        if abs(t) >= 0.75: out[f] = round(t, 1)
    if k.startswith("step_"): surf[k] = round(TARGET[k[5:]] - (m + STEP_TRIM.get(k[5:], 0.0)), 1)
print("const FILE :=", json.dumps(dict(sorted(out.items()))))
print("const SURF :=", json.dumps(surf))
