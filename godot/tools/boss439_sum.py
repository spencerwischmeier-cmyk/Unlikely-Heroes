#!/usr/bin/env python3
"""boss439: pool Crane Bot readability logs (--boss439-log) from several runs.
Usage: boss439_sum.py <log or dir> [...]"""
import sys, os, glob, re
from collections import defaultdict, Counter

def files(args):
    for a in args:
        if os.path.isdir(a):
            yield from sorted(glob.glob(os.path.join(a, "*.log")))
        else:
            yield a

def short(w):
    # scenery:<body>@(x, y, z) -> scenery@(x, y, z)
    m = re.match(r"scenery:.*?@\(([^)]*)\)", w)
    return "scenery@(" + m.group(1) + ")" if m else w

def main(args):
    atk = defaultdict(lambda: [0, 0.0, 0, 0, 0])      # n, read sum, seen, last ok, warned (not seen)
    atk_why = defaultdict(Counter)
    ph = defaultdict(lambda: [0, 0.0])
    ph_why = defaultdict(Counter)
    fr = [0, 0.0]
    fr_why = Counter()
    tog = [0, 0, 0]
    cards = [0, 0, 0]
    ah = defaultdict(lambda: [0, 0, 0, 0, 0])   # boss449 AHURT: n, hurt volleys, unseen, unseen+hurt, covered (>=50%)
    n = 0
    for p in files(args):
        n += 1
        for line in open(p):
            w = line.split()
            if not w:
                continue
            if w[0] == "ATK":
                k = w[1]
                d = dict(zip(w[2::2], w[3::2]))
                a = atk[k]
                a[0] += 1; a[1] += float(d["read"]); a[2] += d["seen"] == "true"; a[3] += d["last"] == "ok"; a[4] += d.get("warned") == "true"
                if d["seen"] != "true" and d.get("warned") != "true":
                    atk_why[k][short(d["last"])] += 1
            elif w[:2] == ["SUM", "phase"]:
                t = int(w[4]); ph[w[2]][0] += t; ph[w[2]][1] += t * float(w[6])
                for x in w[7:]:
                    if ":" in x and not x.startswith("scenery"):
                        k2, v = x.rsplit(":", 1); ph_why[w[2]][k2] += int(v)
            elif w[:2] == ["SUM", "frame"]:
                t = int(w[3]); fr[0] += t; fr[1] += t * float(w[5])
            elif w[:2] == ["SUM", "frame_why"]:
                fr_why[short(" ".join(w[2:-1]))] += int(w[-1])
            elif w[0] == "AHURT":
                d = dict(zip(w[2::2], w[3::2])); a = ah[w[1]]
                hurt = int(d["hurt"]) > 0; unseen = d["seen"] != "true"
                a[0] += 1; a[1] += hurt; a[2] += unseen; a[3] += unseen and hurt; a[4] += float(d["cover"]) >= 0.5
            elif w[:2] == ["SUM", "cards"]:
                cards[0] += int(w[3]); cards[1] += int(w[5]); cards[2] += int(w[7])
            elif w[:2] == ["SUM", "together"]:
                tog[0] += int(w[3]); tog[1] += int(w[5]); tog[2] += int(w[7])
    print(f"{n} logs")
    print("attack        n   read  seen  warned  last_ok  neither, because")
    for k in sorted(atk):
        a = atk[k]
        print(f"{k:12} {a[0]:3}  {a[1]/a[0]:.2f}  {a[2]:3}   {a[4]:3}    {a[3]:3}     {dict(atk_why[k])}")
    print("phase        ticks  read")
    for k in sorted(ph):
        print(f"{k:12} {ph[k][0]:6}  {ph[k][1]/max(1,ph[k][0]):.2f}  {dict(ph_why[k].most_common(4))}")
    print(f"framing: {fr[0]} ticks, crane readable {fr[1]/max(1,fr[0]):.3f}; top reasons {fr_why.most_common(6)}")
    print(f"together (boss tell + add fusing/aiming): {tog[0]} ticks, boss ok {tog[1]}, add ok {tog[2]}")
    if ah:
        print("hurt after a tell (0.8 s; any source)   n  hurt  unseen  unseen+hurt  Vesk covered")
        for k in sorted(ah):
            a = ah[k]; print(f"  {k:12} {a[0]:3}  {a[1]:3}   {a[2]:3}      {a[3]:3}         {a[4]:3}")
    if cards[0]:
        print(f"tip cards up during a tell: {cards[0]} ticks, crane under the cards {cards[1]}, dimmed then {cards[2]}")

if __name__ == "__main__":
    main(sys.argv[1:] or ["."])
