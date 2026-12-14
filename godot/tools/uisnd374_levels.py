#!/usr/bin/env python3
"""uisnd374: loudest-100 ms level (dBFS, 100 Hz high-passed) and sample peak of each UI/feedback sound file.
Run from godot/: python3 -I tools/uisnd374_levels.py > scripts/level/uisnd374/levels.json
Files are the keys in uisnd374.gd FAM plus their pick-group variants (name_N)."""
import json, os, re, subprocess, sys
import numpy as np
D = "audio/sfx/"
src = open("scripts/level/uisnd374/uisnd374.gd").read()
keys = set(re.findall(r'"([a-z0-9_]+)": "(?:nav|confirm|pickup|find|streak|sting|warn|shop)"', src))
files = {}
for f in sorted(os.listdir(D)):
    if not (f.endswith(".ogg") or f.endswith(".mp3")): continue
    b = f.rsplit(".", 1)[0]
    m = re.match(r"^(.+)_(\d+)$", b)
    k = b if b in keys else (m.group(1) if m and m.group(1) in keys else None)
    if k is None: continue
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", D + f, "-af", "highpass=f=100,highpass=f=100", "-ac", "1", "-ar", "44100",
                        "-f", "f32le", "-"], capture_output=True)
    x = np.frombuffer(r.stdout, dtype=np.float32)
    if len(x) == 0: continue
    w = 4410
    if len(x) < w: x = np.pad(x, (0, w - len(x)))
    c = np.convolve(x * x, np.ones(w) / w, mode="valid")
    files[b] = {"key": k, "lvl": round(10 * np.log10(max(c.max(), 1e-12)), 1),
                "peak": round(20 * np.log10(max(float(np.abs(x).max()), 1e-9)), 1), "len": round(len(x) / 44100, 2)}
json.dump(files, sys.stdout, indent=0, sort_keys=True)
