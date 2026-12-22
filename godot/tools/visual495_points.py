#!/usr/bin/env python3
"""visual495 waypoints from reach418 route recordings.
visual495_points.py <recording.tsv> <name> <step m> > points.tsv
Keeps a grounded sample whenever Vesk is <step> m or more from every kept one; yaw and pitch are the recorded camera's."""
import csv, math, sys
rec, name, step = sys.argv[1], sys.argv[2], float(sys.argv[3])
kept = []
with open(rec) as f:
    for r in csv.DictReader(f, delimiter="\t"):
        try: v = {k: float(x) for k, x in r.items()}
        except (TypeError, ValueError): continue
        if v["gr"] < 1: continue
        p = (v["px"], v["py"], v["pz"])
        if any(math.dist(p, q) < step for q in kept): continue
        kept.append(p)
        yaw = math.degrees(math.atan2(v["fx"], v["fz"]))
        pitch = math.degrees(math.asin(max(-1.0, min(1.0, v["fy"]))))
        print("%s_%02d\t%.2f\t%.2f\t%.2f\t%.1f\t%.1f" % (name, len(kept) - 1, *p, yaw, pitch))
