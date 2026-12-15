#!/usr/bin/env python3
"""teach415: first need / first shown / gap / first-try fail table from --teach415-log TSVs.

usage: teach415_sum.py <story-auto tsv> <dir with <tag>_<zone>.tsv zone runs> <tag> [more tags...]
Story order comes from the story-auto log. Per item: the first zone (story order) whose runs show the need, the
earliest teaching moment before it (earlier zones count as 'before'), the gap, and how many runs had Vesk hurt by
it within the fail window after the first need."""
import sys, re, glob, os, statistics

def load(p):
    rows = []
    for ln in open(p, encoding="utf-8", errors="replace"):
        a = ln.rstrip("\n").split("\t")
        if len(a) < 4: continue
        try: t = float(a[0])
        except ValueError: continue
        rows.append((t, a[1], a[2], a[3], a[4] if len(a) > 4 else ""))
    return rows

# key, label, need (type, key), show regex (over SHOW detail / VOICE id+text), fail (hurt kind regex, window s)
ITEMS = [
    ("wrench",  "Wrench (melee)",            ("CLOSE", "*"),      r"wrench|F to swing|\{melee\}|swing first", (r"roller", 6)),
    ("roller",  "Scrap Roller",              ("SEEN", "roller"),  r"roller|wrench them|bots incoming", (r"roller", 15)),
    ("fuse",    "Roller fuse ring",          ("NEED", "fuse"),    r"RED RING|out of the ring|fuse", (r"roller@[0-3]\b", 3)),
    ("hornet",  "Tin Hornet / blaster",      ("SEEN", "hornet"),  r"hornet|flyer|BLASTER|click to fire|shoot it", (r"hornet", 15)),
    ("plated",  "Plated Roller shell",       ("CLOSE", "plated"),  r"plated|plating|bounce off|shell|PLATED", (r"plated", 15)),
    ("crew",    "Work Crew",                 ("SEEN", "crew"),    r"work crew|crew|rivet|glint|barricade", (r"crew", 15)),
    ("glint",   "Crew rivet glint (dash)",   ("NEED", "glint"),   r"glint|rivet's coming|rivet", (r"crew", 5)),
    ("chief",   "Crew Chief",                ("SEEN", "chief"),   r"chief", (r"chief", 15)),
    ("crane",   "Crane Bot slam ring",       ("NEED", "boss", "CRANE BOT"),    r"red ring|take down the crane", (r"crane", 20)),
    ("magnet",  "Yard magnet box",           ("FLOAT", "HIT THE MAGNET BOX"),  r"blue ring|TURN THE YARD", (None, 0)),
    ("latch",   "Counterweight latch",       ("FLOAT", "SHOOT THE LATCH"),     r"striped ring|TURN THE YARD", (None, 0)),
    ("dash",    "Dash",                      ("NEED", "glint"),   r"\bdash", (None, 0)),
    ("swing",   "Hook swing",                ("ZONE", "mast_climb"), r"hook|SWING:|swing from|ring and swing|swing down|grab a ring", (None, 0)),
    ("rail",    "Rail grind",                ("ZONE", "turbines"),   r"\brail\b|grind", (None, 0)),
    ("djump",   "Double jump / glide",       ("ZONE", "gardens"),    r"double jump|jump again|jetpack|glide", (None, 0)),
]

def shows(rows, rx):
    out = []
    r = re.compile(rx, re.I)
    for t, z, ty, k, d in rows:
        if ty == "SHOW" and k in ("sub", "objective") and False: pass
        if ty in ("SHOW", "VOICE"):
            txt = (k + " " + d) if ty == "VOICE" else d
            if ty == "SHOW" and k == "sub": continue      # the voice row already has the text
            if r.search(txt): out.append((t, z, ty, k, d))
    return out

def need_t(rows, need):
    ty, key = need[0], need[1]
    det = need[2] if len(need) > 2 else None
    for t, z, a, k, d in rows:
        if ty == "ZONE" and a == "ZONE" and k == "enter" and d == key: return t
        if ty == "FLOAT" and a == "SHOW" and k == "float" and key in d: return t
        if ty == a and (key == "*" or k == key or k.startswith(key + "_")) and (det is None or d == det): return t
    return None

def main():
    sa = load(sys.argv[1]); d = sys.argv[2]; tags = sys.argv[3:]
    order = []
    for t, z, a, k, dd in sa:
        if a == "ZONE" and k == "enter" and dd not in order: order.append(dd)
    runs = {}   # zone -> [rows per run]
    for tag in tags:
        for p in sorted(glob.glob(os.path.join(d, tag + "_*.tsv"))):
            z = os.path.basename(p)[len(tag) + 1:-4].split("__")[0]
            runs.setdefault(z, []).append((p, load(p)))
    print("| Item | First needed | Shown before (earliest) | Gap s (median) | Hurt by it in first window | Runs |")
    print("|---|---|---|---|---|---|")
    for key, label, need, rx, fail in ITEMS:
        hit = None
        for z in order:
            if need[0] == "ZONE" and need[1] == z: hit = z; break
            rs = runs.get(z, [])
            if any(need_t(r, need) is not None for _, r in rs): hit = z; break
        if hit is None:
            print(f"| {label} | (not reached) | | | | |"); continue
        before = []
        for z in order[:order.index(hit)]:
            for _, r in runs.get(z, []): before += [(z, s) for s in shows(r, rx)]
        # story-auto rows before the zone is entered (lines between zones)
        tz = need_t(sa, ("ZONE", hit))
        if tz is not None: before += [("story", s) for s in shows([x for x in sa if x[0] < tz], rx)]
        gaps, fails, nrun = [], 0, 0
        first_in = None
        for p, r in runs.get(hit, []):
            nt = need_t(r, need)
            if nt is None: continue
            nrun += 1
            sh = [s for s in shows(r, rx) if s[0] <= nt + 0.01]
            if sh:
                gaps.append(nt - sh[0][0])
                if first_in is None: first_in = sh[0]
            else:
                after = [s for s in shows(r, rx) if s[0] > nt]
                gaps.append(-(after[0][0] - nt) if after else float("nan"))
            if fail[0]:
                fr = re.compile(fail[0])
                if any(a in ("HURT", "DOWN") and nt <= t <= nt + fail[1] and fr.search(k) for t, z, a, k, dd in r): fails += 1
        if need[0] == "ZONE" and tz is not None:
            nrun = 1; sh = shows([x for x in sa if x[0] <= tz + 0.01], rx)
            gaps = [tz - sh[-1][0]] if sh else [float("nan")]
            first_in = sh[-1] if sh else None
        src = ""
        if before: src = f"{before[0][0]}: {before[0][1][3]} '{before[0][1][4][:60]}'"
        elif first_in: src = f"same zone: {first_in[3]} '{first_in[4][:60]}'"
        else: src = "none"
        g = [x for x in gaps if x == x]
        gs = ("earlier zone" if before else (f"{statistics.median(g):+.1f}" if g else "never"))
        fr = f"{fails}/{nrun}" if fail[0] else "-"
        print(f"| {label} | {hit} | {src} | {gs} | {fr} | {nrun} |")

if __name__ == "__main__":
    main()
