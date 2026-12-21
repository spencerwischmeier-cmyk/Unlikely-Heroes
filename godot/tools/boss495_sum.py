#!/usr/bin/env python3
"""boss495: how a Crane Bot fight flowed, from the enemy test's own log lines.
  tools/boss495_sum.py <label>=<glob of logs> [<label>=<glob> ...]
Run: --enemy-test=zone --story-from=yard --et-bot [--et-weak] --no-cutscenes --et-secs=300 --boss198-log"""
import glob, re, sys
from collections import Counter

ATK = {"slam", "spray", "crew", "sweep_wind", "quake_wind", "deck"}
ST = re.compile(r"t=([\d.]+) boss (\w+) p(\d) hp (-?\d+)")
BAL = re.compile(r"weak (\w+) .*result (.*?) fight_t ([\d.]+) dmg ([\d.]+) downs (\d+) hits (\d+)")
HIT = re.compile(r"\[boss198\] hit (.*?) lost (\d+)")


def fight(path):
    rows, hits, bal, errs = [], Counter(), None, 0
    for line in open(path, errors="replace"):
        if (m := ST.search(line)):
            rows.append((float(m[1]), m[2], int(m[3]), int(m[4])))
        elif (m := BAL.search(line)):
            bal = m
        elif (m := HIT.search(line)):
            hits[re.sub(r" \(.*", "", m[1])] += 1
        errs += "SCRIPT ERROR" in line
    spans = [(a[0], b[0] - a[0], a[1], a[2], a[3]) for a, b in zip(rows, rows[1:])]
    # (a slam straight out of a hold is the second drop of a pair, not a new attack)
    pairs = sum(a[2] == "hold" and b[2] == "slam" for a, b in zip(spans, spans[1:]))
    atk = [(s[0], s[2], s[3]) for i, s in enumerate(spans)
           if s[2] in ATK and not (s[2] == "slam" and i and spans[i - 1][2] == "hold")]
    three = sum(a[1] == b[1] == c[1] for a, b, c in zip(atk, atk[1:], atk[2:]))
    rep2 = sum(a[1] == b[1] and a[2] == b[2] == 2 for a, b in zip(atk, atk[1:]))
    dur = lambda st: sum(s[1] for s in spans if s[2] in st)
    ot = next((r[0] for r in rows if r[1] == "overtime"), None)
    dy = next((r[0] for r in rows if r[1] == "dying"), None)
    ot_hp = [s for s in rows if s[1] in ("overtime", "deck")][:2]
    span = (dy or rows[-1][0]) - 4.2
    return {
        "path": path, "atk": atk, "hits": hits, "errs": errs, "weak": bal and bal[1] == "true",
        "time": float(bal[3]) if bal else None, "dmg": float(bal[4]) if bal else None,
        "downs": int(bal[5]) if bal else None, "nhits": int(bal[6]) if bal else None,
        "kinds": len({a[1] for a in atk}), "three": three, "rep2": rep2, "n": len(atk), "pairs": pairs,
        "per_min": len(atk) / span * 60, "idle": dur({"idle"}) / span,
        "stand": dy - ot if ot and dy else None,
        "ot_loss": ot_hp[0][3] - ot_hp[1][3] if len(ot_hp) == 2 else None,
        "beaten": bool(dy),
    }


def mean(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else float("nan")


def table(label, fs):
    print(f"\n== {label}: {len(fs)} fights, beaten {sum(f['beaten'] for f in fs)}, script errors {sum(f['errs'] for f in fs)}")
    for k, name in [("time", "fight time s"), ("dmg", "damage taken"), ("nhits", "hits taken"), ("downs", "downs"),
                    ("n", "attacks"), ("per_min", "attacks per min"), ("pairs", "double slams"), ("kinds", "different attacks seen"),
                    ("three", "three in a row"), ("rep2", "same twice running, phase 2"), ("idle", "share idle"),
                    ("stand", "last stand s"), ("ot_loss", "health lost in the roar")]:
        print(f"  {name:30s}{mean([f[k] for f in fs]):8.2f}")
    tot = Counter()
    for f in fs:
        tot.update(f["hits"])
    seen = Counter(k for f in fs for k in {a[1] for a in f["atk"]})
    print("  hits by:", dict(tot.most_common()))
    print("  fights that showed:", dict(seen.most_common()))


for arg in sys.argv[1:]:
    label, pat = arg.split("=", 1)
    fs = [fight(p) for p in sorted(glob.glob(pat))]
    table(label, fs)
    for w in (True, False):
        sub = [f for f in fs if f["weak"] == w]
        if sub and len(sub) != len(fs):
            table(label + (" weak" if w else " strong"), sub)
