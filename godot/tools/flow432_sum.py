#!/usr/bin/env python3
"""flow432: the walks between fights, from a repeat271 TSV written with --flow432-log (story-auto --flow-pace).

usage: flow432_sum.py <run.tsv> [more.tsv ...]          one table per run, then the flattest stretches over all runs
       flow432_sum.py --pair <before.tsv> <after.tsv>   per-stretch before/after (longest flat gap, new things/min)

A stretch = from the end of a fight (or the start) to the next fight, cutscenes taken out, the boss arena excluded.
Inside it, each WIN s window counts as "new" when something new happens on screen or in the ears:
  line (cast/Dodger/citizen voice), dodger (a Dodger beat), card (toast/banner), citizen (a canned clip near the
  camera), find (washer/page/bolts), move (swing hook/rail/bounce pad/lift on the way), view (the view opens / a new
  area), pa (docks PA, Gizmart adverts), amb (an event-like ambient one-shot within AMB_R m: crash, horn, take-off...).
The "flat gap" is the longest run of windows with nothing new.
"""
import sys, collections

WIN = 5.0
AMB_R = 45.0
MIN_STRETCH = 15.0
# one-shots that are beds, Vesk's own, UI, fight or the always-on beacon: never "new"
NOT_AMB = ("s83_beacon", "step_", "land_", "ui_", "fight_", "cutscenes_", "gull_call", "bot_chat", "jump", "dash",
           "hit", "shot", "blaster", "wrench", "melee", "pickup", "nut", "washer", "page", "card", "toast")
PA = ("panic_pa", "plaza_ad", "yard_pa", "giz")

def kind_of(r):
    k, key, extra = r["kind"], r["key"], r["extra"]
    if k == "voice": return "line"
    if k == "dodger": return "dodger"
    if k in ("toast", "banner"): return "card"
    if k in ("anim", "sync"): return "citizen"
    if k in ("find", "move", "view"): return k
    if k == "sfx":
        parts = extra.split("|")
        dist = float(parts[1]) if len(parts) > 1 and parts[1] not in ("", "-1") else -1.0
        if key.startswith(PA): return "pa"
        if any(key.startswith(n) or n in key for n in NOT_AMB): return None
        if dist > AMB_R: return None
        return "amb"
    return None

def load(path):
    rows = []
    with open(path) as f:
        head = f.readline().rstrip("\n").split("\t")
        for line in f:
            v = line.rstrip("\n").split("\t")
            if len(v) < len(head): v += [""] * (len(head) - len(v))
            r = dict(zip(head, v))
            try: r["t"] = float(r["t"])
            except ValueError: continue
            rows.append(r)
    return rows

CIT_REST = 30.0

def stretches(rows):
    """[(from_zone, to_zone, t0, t1, events)] with cutscene time cut out (as gaps the windows skip)"""
    out = []
    fight, cut = False, False
    zone, prev_zone, zone_t = "-", "start", -9.0
    t0 = rows[0]["t"] if rows else 0.0
    cur = {"from": "start", "t0": t0, "ev": [], "cuts": []}
    cut_t = None
    last_cit = {}
    for r in rows:
        if r["kind"] == "state":
            if r["key"] == "zone": prev_zone, zone, zone_t = zone, r["variant"], r["t"]
            elif r["key"] == "fight":
                on = r["variant"] == "1"
                if on and not fight and cur is not None:
                    cur.update(to=zone, t1=r["t"]); out.append(cur); cur = None
                if not on and fight:
                    cur = {"from": prev_zone if r["t"] - zone_t < 1.0 else zone, "t0": r["t"], "ev": [], "cuts": []}
                fight = on
            elif r["key"] == "cut":
                on = r["variant"] == "1"
                if on: cut_t = r["t"]
                elif cut_t is not None and cur is not None: cur["cuts"].append((cut_t, r["t"])); cut_t = None
            if zone == "boss" and cur is not None and not fight:
                cur.update(to="boss", t1=r["t"]); out.append(cur); cur = None
            continue
        if cur is None or fight: continue
        k = kind_of(r)
        if k == "citizen":     # one person's clips: new once per CIT_REST s (a crowd waving on a loop is not news)
            hk = r["variant"]
            if r["t"] - last_cit.get(hk, -99.0) < CIT_REST: continue
            last_cit[hk] = r["t"]
        if k: cur["ev"].append((r["t"], k, r["key"], r["variant"]))
    return [s for s in out if s["t1"] - s["t0"] - sum(b - a for a, b in s["cuts"]) >= MIN_STRETCH]

STRICT = False      # --strict: only the clear-cut news (no ambience, no citizens' canned clips)

def measure(s):
    if STRICT: s = dict(s, ev=[e for e in s["ev"] if e[1] not in ("amb", "citizen")])
    """windows: list of sets of kinds; flat gap s; events/min; where the flat gap starts"""
    t0, t1 = s["t0"], s["t1"]
    wins = []
    t = t0
    while t < t1:
        if any(a <= t < b for a, b in s["cuts"]): t += WIN; continue
        kinds = {k for (et, k, _, _) in s["ev"] if t <= et < t + WIN}
        wins.append((t, kinds))
        t += WIN
    best, run, best_at, run_at = 0, 0, t0, t0
    for (wt, kinds) in wins:
        if kinds: run = 0
        else:
            if run == 0: run_at = wt
            run += 1
            if run > best: best, best_at = run, run_at
    dur = len(wins) * WIN
    n = len({(round(et, 1), k) for (et, k, _, _) in s["ev"]})
    empty = sum(1 for _, k in wins if not k)
    return {"dur": dur, "flat": best * WIN, "flat_at": best_at - t0, "epm": n / max(dur / 60.0, 0.1),
            "empty": empty / max(len(wins), 1), "kinds": collections.Counter(k for (_, k, _, _) in s["ev"])}

def name(s): return "%s>%s" % (s["from"], s.get("to", "?"))

def table(path):
    rows = load(path)
    ss = stretches(rows)
    print("== %s (%d stretches)" % (path, len(ss)))
    print("%-28s %6s %6s %8s %6s %6s  %s" % ("stretch", "dur", "flat", "flat@", "new/m", "empty", "kinds"))
    res = []
    for i, s in enumerate(ss):
        m = measure(s)
        res.append((name(s), i, m, s))
        print("%-28s %6.0f %6.0f %8.0f %6.1f %5.0f%%  %s" % (name(s), m["dur"], m["flat"], m["flat_at"], m["epm"], m["empty"] * 100,
              " ".join("%s:%d" % kv for kv in sorted(m["kinds"].items()))))
    return res

def main(a):
    global STRICT
    if "--strict" in a: STRICT = True; a = [x for x in a if x != "--strict"]
    if a and a[0] == "--pair":
        # --pair b1.tsv,b2.tsv a1.tsv,a2.tsv : per stretch, mean over the runs of each side
        groups = []
        for side in (a[1], a[2]):
            g = collections.defaultdict(list)
            for p in side.split(","):
                for n, _, m, _ in table(p): g[n].append(m)
            groups.append(g)
        bm, cm = groups
        mean = lambda ms, k: sum(m[k] for m in ms) / len(ms)
        print("\n%-24s %18s %18s %18s" % ("stretch", "flat s (worst run)", "new/min", "empty windows"))
        for n in bm:
            if n in cm:
                print("%-24s %6.0f (%2.0f) > %4.0f (%2.0f) %6.1f > %-6.1f %6.0f%% > %3.0f%%" % (n, mean(bm[n], "flat"), max(m["flat"] for m in bm[n]),
                      mean(cm[n], "flat"), max(m["flat"] for m in cm[n]), mean(bm[n], "epm"), mean(cm[n], "epm"),
                      100 * mean(bm[n], "empty"), 100 * mean(cm[n], "empty")))
        return
    allr = []
    for p in a: allr += [(p, r) for r in table(p)]
    print("\n== flattest (longest flat gap):")
    allr.sort(key=lambda x: -x[1][2]["flat"])
    for p, (n, i, m, s) in allr[:16]:
        print("%-28s flat %4.0f s from +%-4.0f of %4.0f s  (%s)" % (n, m["flat"], m["flat_at"], m["dur"], p.split("/")[-1]))

if __name__ == "__main__":
    main(sys.argv[1:])
