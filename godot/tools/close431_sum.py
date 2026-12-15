#!/usr/bin/env python3
"""close431: pool close431 logs (--close431-log) into a per-kind case table.
Usage: close431_sum.py <log or dir> [...]   (dirs are searched for *.log)
Each cell: seconds / spells, summed over the logs; near_s is the time that kind spent within 4 m of Vesk."""
import sys, os, glob, re
from collections import defaultdict

CASES = ["OVERLAP_VESK", "OVERLAP_BOT", "STUCK_VESK", "JITTER", "ORBIT", "SNAP", "FREEZE_UPDOWN", "DASH_THROUGH", "SWING_OVERLAP"]

def files(args):
    for a in args:
        if os.path.isdir(a):
            yield from sorted(glob.glob(os.path.join(a, "**", "*.log"), recursive=True))
        else:
            yield a

def main(args):
    near = defaultdict(float)
    cell = defaultdict(lambda: [0.0, 0])
    n = 0
    for p in files(args):
        n += 1
        for line in open(p):
            if not line.startswith("SUM "):
                continue
            w = line.split()
            k = w[1]
            near[k] += float(w[3])
            for c, v in zip(w[4::2], w[5::2]):
                s, e = v.split("/")
                cell[(k, c)][0] += float(s)
                cell[(k, c)][1] += int(e)
    print(f"{n} logs")
    print("kind".ljust(12) + "near_s".rjust(8) + "".join(c[:10].rjust(12) for c in CASES))
    for k in sorted(near):
        row = k.ljust(12) + f"{near[k]:8.1f}"
        for c in CASES:
            s, e = cell[(k, c)]
            row += (f"{s:.1f}/{e}" if e else "-").rjust(12)
        print(row)

if __name__ == "__main__":
    main(sys.argv[1:] or ["."])
