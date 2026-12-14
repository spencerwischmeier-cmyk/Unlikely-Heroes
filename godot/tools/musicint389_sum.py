#!/usr/bin/env python3
"""musicint389 summary: python3 tools/musicint389_sum.py <log> [--test]

Reads a musicint389_log.gd log (TICK / EVT rows) and prints:
  FIGHT   per fight: track, length, kills, most bots near, the music level by bots near (4+ / 2-3 / 1 / 0),
          the level at the last kill and when the fight music let go, the steepest fall per 0.5 s from the last kill
          to 6 s after combat off, and flags:
            ONE_LEFT   with one bot left the fight theme is within 1 dB of its big-fight level
            HARD_CUT   the music falls more than 6 dB in 0.5 s around the fight's end
            FULL_TAIL  from the last kill to combat off the level stays within 1 dB of the fight level (no resolve)
  BOSS    level by boss health (over 1/2, 1/4-1/2, under 1/4) and the lift; flag NO_LIFT if the last quarter is not
          at least 1.5 dB over the first half
  IDLE    level after 5 s and after 60 s of standing still outside fights; flag IDLE_PUMP if not 3 dB lower
  ARRIVE  per area arrival: level in its first 8 s vs 8-30 s
  MOVE    outside fights: level when running (over 6 m/s) vs walking/still
  VOICE   Music bus amplifier and Music peak with and without a voice line, in fights and calm
--test exits 1 when a flag is left.
"""
import sys
from collections import defaultdict

def load(p):
    ticks, evts = [], []
    for ln in open(p, errors="replace"):
        s = ln.split()
        if not s: continue
        if s[0] == "TICK" and len(s) >= 17:
            ticks.append(dict(t=float(s[1]), track=s[2], lvl=float(s[3]), bus=float(s[4]), lp=float(s[5]), peak=float(s[6]),
                              combat=s[7] == "1", near=int(s[8]), alive=int(s[9]), hull=int(s[10]), boss=float(s[11]),
                              lift=float(s[12]), spd=float(s[13]), still=float(s[14]), talk=s[15] == "1", area=s[16]))
        elif s[0] == "EVT":
            evts.append((float(s[1]), s[2], s[3:]))
    return ticks, evts

def mean(a):
    return sum(a) / len(a) if a else float("nan")

def at(ticks, t):
    best = None
    for k in ticks:
        if k["t"] <= t: best = k
        else: break
    return best

def main():
    p = sys.argv[1]
    test = "--test" in sys.argv
    ticks, evts = load(p)
    flags = []
    # ---- fights
    fights = []
    cur = None
    for k in ticks:
        if k["combat"] and cur is None: cur = dict(t0=k["t"], rows=[], track=k["track"])
        if cur is not None:
            cur["rows"].append(k)
            if not k["combat"]: cur["t1"] = k["t"]; fights.append(cur); cur = None
    kills = [e[0] for e in evts if e[1] == "kill"]
    print("FIGHTS %d" % len(fights))
    for i, f in enumerate(fights):
        rows = [r for r in f["rows"] if r["combat"]]
        trk = max(set(r["track"] for r in rows), key=lambda x: sum(1 for r in rows if r["track"] == x)) if rows else "-"
        fk = [t for t in kills if f["t0"] <= t <= f["t1"]]
        by = {"4+": [], "2-3": [], "1": [], "0": []}
        for r in rows:
            if not r["track"].startswith("combat_"): continue
            if r["t"] < f["t0"] + 2.0: continue   # fade in
            b = "4+" if r["near"] >= 4 else ("2-3" if r["near"] >= 2 else str(r["near"]))
            by[b].append(r["lvl"])
        big = mean(by["4+"] + by["2-3"])
        one = mean(by["1"])
        fl = []
        if trk.startswith("combat_") and len(by["1"]) >= 8 and one == one and big == big and one > big - 1.0: fl.append("ONE_LEFT")
        lk = fk[-1] if fk else None
        steep = 0.0
        tail_full = False
        if lk is not None:
            win = [r for r in ticks if lk - 0.5 <= r["t"] <= f["t1"] + 6.0]
            for a in range(len(win)):
                for b in range(a + 1, len(win)):
                    if win[b]["t"] - win[a]["t"] > 0.5: break
                    steep = max(steep, win[a]["lvl"] - win[b]["lvl"])
            pre = [r["lvl"] for r in ticks if lk - 4.0 <= r["t"] <= lk]
            tail = [r["lvl"] for r in ticks if lk + 1.0 <= r["t"] <= f["t1"]]
            if pre and tail and f["t1"] - lk > 3.0 and min(tail) > mean(pre) - 1.0 and trk.startswith("combat_"): tail_full = True
            if steep > 6.0: fl.append("HARD_CUT")
            if tail_full: fl.append("FULL_TAIL")
        lv_lk = at(ticks, lk)["lvl"] if lk is not None and at(ticks, lk) else float("nan")
        lv_off = at(ticks, f["t1"])["lvl"] if at(ticks, f["t1"]) else float("nan")
        print("FIGHT %2d %7.1f-%7.1f %-11s %5.1f s kills %2d max near %d  lvl 4+ %5.1f 2-3 %5.1f 1 %5.1f 0 %5.1f  last kill %+5.1f -> off %+5.1f (%.1f s)  steepest %.1f dB/0.5s  %s" % (
            i, f["t0"], f["t1"], trk, f["t1"] - f["t0"], len(fk), max([r["near"] for r in rows] or [0]), mean(by["4+"]), mean(by["2-3"]), one, mean(by["0"]),
            lv_lk, lv_off, (f["t1"] - lk) if lk is not None else -1, steep, " ".join(fl)))
        flags += ["FIGHT %d %s" % (i, x) for x in fl]
    # ---- boss
    br = [r for r in ticks if r["boss"] >= 0.0]
    if br:
        a = [r["lvl"] for r in br if r["boss"] > 0.5]
        b = [r["lvl"] for r in br if 0.25 < r["boss"] <= 0.5]
        c = [r["lvl"] for r in br if 0.0 < r["boss"] <= 0.25]
        lift = mean([r["lift"] for r in br if 0.0 < r["boss"] <= 0.25])
        tracks = sorted(set(r["track"] for r in br))
        print("BOSS  lvl over 1/2 %5.1f  1/4-1/2 %5.1f  last 1/4 %5.1f  lift %.2f  tracks %s" % (mean(a), mean(b), mean(c), lift, ",".join(tracks)))
        if c and a and mean(c) < mean(a) + 1.5: flags.append("BOSS NO_LIFT"); print("  NO_LIFT")
    # ---- idle
    calm = [r for r in ticks if not r["combat"] and not r["track"].startswith("boss") and r["track"] != "-"]
    i5 = [r["lvl"] for r in calm if 4.0 <= r["still"] <= 8.0]
    i60 = [r["lvl"] for r in calm if r["still"] >= 60.0]
    lp60 = [r["lp"] for r in calm if r["still"] >= 60.0]
    if i60:
        print("IDLE  lvl at 5 s still %5.1f  at 60 s+ %5.1f (%d ticks)  low-pass %5.0f Hz" % (mean(i5), mean(i60), len(i60), mean(lp60)))
        if mean(i60) > mean(i5) - 3.0: flags.append("IDLE_PUMP"); print("  IDLE_PUMP")
        # back: the first 2 s after moving again
        back = []
        for j in range(1, len(ticks)):
            if ticks[j - 1]["still"] >= 60.0 and ticks[j]["still"] < 0.5:
                t0 = ticks[j]["t"]; w = [r["lvl"] for r in ticks if t0 + 1.5 <= r["t"] <= t0 + 2.5]
                back.append(mean(w))
        if back: print("IDLE  back 2 s after moving: %5.1f" % mean(back))
    else:
        print("IDLE  no 60 s still outside fights")
    # ---- arrivals
    for t, kind, rest in evts:
        if kind != "area" or len(rest) < 3 or rest[0] == "": continue
        a8 = [r["lvl"] for r in ticks if t <= r["t"] < t + 8.0 and not r["combat"]]
        b8 = [r["lvl"] for r in ticks if t + 8.0 <= r["t"] < t + 30.0 and not r["combat"]]
        tr = at(ticks, t + 8.0)
        print("ARRIVE %7.1f %-9s -> %-9s first 8 s %5.1f  then %5.1f  (%s)" % (t, rest[0], rest[2], mean(a8), mean(b8), tr["track"] if tr else "-"))
    # ---- moving
    run = [r["lvl"] for r in calm if r["spd"] > 6.0]
    walk = [r["lvl"] for r in calm if r["spd"] < 3.0]
    print("MOVE  outside fights: running %5.1f (%d)  walking/still %5.1f (%d)" % (mean(run), len(run), mean(walk), len(walk)))
    # ---- voice
    for lab, rows in (("fight", [r for r in ticks if r["combat"]]), ("calm", calm)):
        on = [r for r in rows if r["talk"]]; off = [r for r in rows if not r["talk"]]
        print("VOICE %-5s with a line: bus %5.1f dB peak %5.1f (%d)  without: bus %5.1f peak %5.1f (%d)" % (
            lab, mean([r["bus"] for r in on]), mean([r["peak"] for r in on if r["peak"] > -100]), len(on),
            mean([r["bus"] for r in off]), mean([r["peak"] for r in off if r["peak"] > -100]), len(off)))
    print("FLAGS %d %s" % (len(flags), "; ".join(flags)))
    if test: sys.exit(1 if flags else 0)

main()
