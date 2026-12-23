#!/usr/bin/env python3
"""g658: python3 g658_census.py <g658_probe.gd's file> [lights|all]   Gathers glowing points into lamps and lists, per kind, how many have a light
or a light pool of their own (light within NEAR m, pool under them within 4 m). `lights` lists lights with no glow within 2 m instead."""
import sys, re, collections, numpy as np
NEAR = 1.8
def load(p):
    G, L, P = [], [], []
    for l in open(p):
        a = l.rstrip("\n").split("\t")
        if a[0] == "GLOW": G.append((a[1], a[2], np.array([float(x) for x in a[3].split()]), np.array([[float(x) for x in q.split()] for q in a[4].split(",")])))
        elif a[0] == "LIGHT": L.append((a[1], np.array([float(x) for x in a[2].split()]), float(a[3]), float(a[4]), a[5] == "true", a[6], a[7], a[8]))
        elif a[0] == "POOL": P.append((a[1], np.array([float(x) for x in a[2].split()]), float(a[3])))
    return G, L, P
def split(v, c=0.35):      # points -> groups that hang together
    k = np.floor(v / c).astype(int); cells = collections.defaultdict(list)
    for i, q in enumerate(map(tuple, k)): cells[q].append(i)
    out = []; left = set(cells)
    while left:
        st = [left.pop()]; g = []
        while st:
            q = st.pop(); g += cells[q]
            for d in np.ndindex(3, 3, 3):
                n = (q[0]+d[0]-1, q[1]+d[1]-1, q[2]+d[2]-1)
                if n in left: left.remove(n); st.append(n)
        out.append(v[g])
    return out
def lamps(G):
    R = []
    for path, mat, col, v in G:
        for c in split(v):
            lo, hi = c.min(0), c.max(0); R.append(dict(path=path, mat=mat, col=col, at=(lo+hi)/2, size=hi-lo))
    return R
def kind(p): return re.sub(r"\d+", "#", re.sub(r"@(\w+)@\d+", r"\1", p.split(":")[0]))
if __name__ == "__main__":
    G, L, P = load(sys.argv[1]); mode = sys.argv[2] if len(sys.argv) > 2 else ""
    R = lamps(G); LP = np.array([l[1] for l in L]); ok = np.array([l[2] > 0.05 for l in L]); PP = np.array([p[1] for p in P]) if P else np.zeros((0, 3))
    if mode == "lights":
        A = np.array([r["at"] for r in R])
        for l in L:
            v = np.vstack([g[3] for g in G]) if "V" not in globals() else V; globals()["V"] = v
            d = np.sqrt(((v - l[1]) ** 2).sum(1)).min()
            if d > 2.0: print("%-70s at %s  energy %.2f range %.1f fade %s %s %s  glow %.1f m off" % (l[0][-70:], np.round(l[1], 1), l[2], l[3], l[5], l[6], l[7], d))
        sys.exit()
    T = collections.defaultdict(list)
    for r in R:
        if r["size"].max() > 1.4 and mode != "all": continue
        d = np.sqrt(((LP - r["at"]) ** 2).sum(1)); d[~ok] = 99; r["light"] = d.min()
        q = PP - r["at"] if len(PP) else np.zeros((0, 3)); r["pool"] = any((abs(q[:, 0]) < 1.5) & (abs(q[:, 2]) < 1.5) & (q[:, 1] < 0) & (q[:, 1] > -5.0)) if len(q) else False
        T[(kind(r["path"]), r["mat"][:22], tuple(np.round(r["col"], 1)))].append(r)
    for k, v in sorted(T.items(), key=lambda e: -len(e[1])):
        lit = sum(r["light"] < NEAR for r in v); po = sum(r["pool"] for r in v)
        if lit < len(v) or mode == "all": print("%4d lamps, %3d with a light, %3d with a pool | %s | %s | glow %s | %.2f m | e.g. %s" % (len(v), lit, po, k[0][-62:], k[1], k[2], np.median([r["size"].max() for r in v]), np.round(v[0]["at"], 1)))
