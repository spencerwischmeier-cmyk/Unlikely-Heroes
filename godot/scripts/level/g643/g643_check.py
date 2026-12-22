"""g643 (dev only): python3 g643_check.py <file from g643_dump.gd>
Finds two different paints lying in one plane (within 0.5 mm, same way up) inside a shape, where they can be seen: Forward+ can't
tell which is in front, so the patch crawls with stripes. Prints the pair, the area and where it is."""
import sys, collections, numpy as np
GAP = 0.0005; MIN = 2e-5     # m, m2
tris = collections.OrderedDict()
for l in open(sys.argv[1]):
    p = l.split(); tris.setdefault(p[0], []).append((int(p[1]), p[2], [float(x) for x in p[3:12]], [float(x) for x in p[12:15]]))

def clip(a, b):
    if (b[1] - b[0])[0] * (b[2] - b[0])[1] - (b[1] - b[0])[1] * (b[2] - b[0])[0] < 0: b = b[::-1]
    poly = list(a)
    for e in range(3):
        c0, c1 = b[e], b[(e + 1) % 3]; d = c1 - c0; out = []
        s = [d[0] * (q[1] - c0[1]) - d[1] * (q[0] - c0[0]) for q in poly]
        for k in range(len(poly)):
            q, r, sq, sr = poly[k], poly[(k + 1) % len(poly)], s[k], s[(k + 1) % len(poly)]
            if sq >= 0: out.append(q)
            if (sq >= 0) != (sr >= 0): out.append(q + (r - q) * (sq / (sq - sr)))
        poly = out
        if len(poly) < 3: return 0.0, None
    P = np.array(poly); x, y = P[:, 0], P[:, 1]
    return abs(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1))) / 2, P.mean(0)

def seen(o, n, V):
    """does any of 17 directions out of the patch get away from the shape"""
    u = np.cross(n, [0, 1, 0] if abs(n[1]) < .9 else [1, 0, 0]); u /= np.linalg.norm(u); w = np.cross(n, u)
    for t, k in [(0, 1), (.7, 8), (1.2, 8)]:
        for i in range(k):
            a = 2 * np.pi * i / k; d = np.cos(t) * n + np.sin(t) * (np.cos(a) * u + np.sin(a) * w)
            e1 = V[:, 1] - V[:, 0]; e2 = V[:, 2] - V[:, 0]; h = np.cross(d, e2); det = (e1 * h).sum(1); ok = np.abs(det) > 1e-14; inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
            s = o + n * 0.0008 - V[:, 0]; a_ = inv * (s * h).sum(1); q = np.cross(s, e1); b_ = inv * (q @ d); t_ = inv * (e2 * q).sum(1)
            if not (ok & (a_ >= 0) & (b_ >= 0) & (a_ + b_ <= 1) & (t_ > 0)).any(): return True
    return False

for name, T in tris.items():
    look = np.array([t[0] for t in T]); mat = [t[1] for t in T]; V = np.array([t[2] for t in T]).reshape(-1, 3, 3); C = np.array([t[3] for t in T])
    n = -np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); ar = np.linalg.norm(n, axis=1) / 2; good = ar > 1e-7
    n[good] /= (2 * ar[good])[:, None]; lo = V.min(1); hi = V.max(1)
    grid = collections.defaultdict(list); cell = 0.06
    found = collections.defaultdict(lambda: [0.0, 0, None]); done = set()
    for i in np.nonzero(good)[0]:
        a = np.floor(lo[i] / cell).astype(int); b = np.floor(hi[i] / cell).astype(int)
        for x in range(a[0], b[0] + 1):
            for y in range(a[1], b[1] + 1):
                for z in range(a[2], b[2] + 1): grid[x, y, z].append(i)
    for ids in grid.values():
        ids = np.array(ids); N = n[ids]; D = (N * V[ids, 0]).sum(1); G = N @ N.T > 0.9998
        ai, bi = np.nonzero(np.triu(G, 1))
        i, j = ids[ai], ids[bi]
        far = np.abs(((V[j] - V[i][:, :1]) * n[i][:, None]).sum(2)).max(1) if len(i) else np.zeros(0)
        ok = (far < GAP) & ((look[i] != look[j]) | (np.abs(C[i] - C[j]).max(1) > 0.06))
        for p, q in zip(i[ok], j[ok]):
            if (p, q) in done: continue
            done.add((p, q)); m = n[p]; u = np.cross(m, [0, 1, 0] if abs(m[1]) < .9 else [1, 0, 0]); u /= np.linalg.norm(u); w = np.cross(m, u)
            s, c = clip(np.stack([V[p] @ u, V[p] @ w], 1), np.stack([V[q] @ u, V[q] @ w], 1))
            if s < 1e-7: continue
            at = c[0] * u + c[1] * w + m * (V[p, 0] @ m)
            if not seen(at, m, V): continue
            k = (look[p], mat[p], look[q], mat[q], tuple(np.round(m, 1) + 0.0)); f = found[k]; f[0] += s; f[1] += 1; f[2] = np.round(at, 3)
    rows = [(v, k) for k, v in found.items() if v[0] > MIN]
    print("%-16s %6d triangles: %d patches, %.1f cm2" % (name, len(T), len(rows), 1e4 * sum(r[0][0] for r in rows)))
    for v, k in sorted(rows, key=lambda r: -r[0][0])[:12]: print("    %7.2f cm2  %d %s / %d %s  facing %s  near %s (%d)" % (v[0] * 1e4, *k[:4], k[4], v[2], v[1]))
