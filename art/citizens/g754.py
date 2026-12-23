"""g754: cleans the citizens' color textures up close (PC): the originals and the five outfits of citlook495.py.

The bodies are cut into 260 to 530 small patches, and at their edges the paint often belongs to the patch next door: pale and
dark hairlines and flecks all over skin and clothes. Each body point is compared with the paint round it ON THE BODY, across
the cuts, and what matches nothing there takes the color of its nearest neighbour. Also put right by place: shirt print on
the goat's ears and face, the red smudge on the mole's temple, chalky rims on the bird's recolored cuffs, and small white
paint chips. Then the outfits are made from the clean paint with citlook495.py's own colors.
Also writes round pupils to lay over the painted ones (scripts/level/g754/g754_eyes.gd).
Writes godot/models/citizens/looks/g754_cit_<kind>_<0..5>.webp (512 px, as before). No outside service.

    godot --headless --path godot -s res://scripts/level/g644/g644_dump.gd -- /tmp/g644
    python3 art/citizens/g754.py /tmp/g644 [kind]          (numpy, scipy, Pillow)
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import citlook495 as C
import g644 as G

S = 512
OFF = np.array([.75, 1, 1])      # lightness counts a little less, as in citlook495


def patch_edge(uv, tri, v, hit):
    """how far (texels) each covered texel is from the edge of its own patch"""
    key = np.unique(np.round(np.hstack([uv * 8192, v * 1e4])).astype(int), axis=0, return_inverse=True)[1].ravel()
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    t = key[tri]
    e = np.vstack([t[:, :2], t[:, 1:]])
    lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(key.max() + 1,) * 2), False)[1]
    ids, _ = G.raster(uv[tri].reshape(-1, 2), np.arange(len(tri) * 3).reshape(-1, 3), np.repeat(lab[t[:, 0]], 3)[:, None].astype(np.float32), S)
    ids = np.where(hit, np.round(ids[..., 0]), -1).astype(int)
    d = np.zeros((S, S), int); m = hit.copy()
    for _ in range(4):
        d += m
        n = m.copy()
        for ax in (0, 1):
            for s in (1, -1): n &= np.roll(m, s, ax) & (np.roll(ids, s, ax) == ids)
        m = n
    return d


def clean(lab, pos, nor, hit, edge, protect):
    out = lab.copy()
    P, N = pos[hit], nor[hit]
    c = lab[hit]; e = edge[hit]; keep = protect[hit]
    q = np.hstack([P, N * .02])           # a fold's two sides are not neighbours
    good = e >= 3
    tree = cKDTree(q[good]); cg = c[good]
    # 1. edge paint that is like nothing within a few texels on the body
    who = np.nonzero((e <= 2) & ~keep)[0]
    dist, idx = tree.query(q[who], 14)
    near = cg[idx]
    dE = np.linalg.norm((near - c[who][:, None]) * OFF, axis=-1)
    bad = np.sort(dE, 1)[:, 2] > 7
    # but a painted line that carries on across the cut (a mouth, a hem) is meant
    at = np.argwhere(hit)
    _, idc = cKDTree(q).query(q[who], 24)
    far = np.abs(at[idc] - at[who][:, None]).max(-1) > 8
    like = np.linalg.norm((c[idc] - c[who][:, None]) * OFF, axis=-1) < 9
    bad &= (far & like).sum(1) < 2
    w = 1 / (dist[bad][:, :4] + .002); w /= w.sum(1, keepdims=True)
    fix = c.copy(); fix[who[bad]] = (near[bad][:, :4] * w[..., None]).sum(1)
    n1 = bad.sum()
    # 2. small chips much lighter than what is round them
    tree = cKDTree(q[good])
    who = np.nonzero(~keep)[0]
    _, idx = tree.query(q[who], 60)
    near = fix[good][idx]
    med = np.median(near, 1); hi = np.percentile(near[..., 0], 80, axis=1)
    chip = (fix[who][:, 0] > hi + 6) & (fix[who][:, 0] > med[:, 0] + 11)
    fix[who[chip]] = med[chip] + (fix[who[chip]] - med[chip]) * .2
    out[hit] = fix
    return out, n1, chip.sum()


def bake(d, k):
    v, n, t, uv, tri = G.load(d, k)
    A, hit = G.raster(uv, tri, np.hstack([v, n]), S)
    pos, nor = A[..., :3], G.unit(A[..., 3:6])
    x, y, z = np.abs(pos[..., 0]), pos[..., 1], pos[..., 2]
    lab = C.to_lab(np.asarray(Image.open(os.path.join(C.CIT, "cit_%s_0_Image_0.png" % k)).convert("RGB"), float))
    eye = G.eyes(k, lab, np.where(hit[..., None], pos, 0)) > .05
    protect = ndi.binary_dilation(eye, iterations=2)
    lab0 = lab.copy()
    ch = np.hypot(lab[..., 1], lab[..., 2])
    if k == "goat":            # the shirt's print belongs on the shirt
        head = hit & (y > 1.36) & (x > .15)
        print_ = head & ((lab[..., 1] < -6) | (lab[..., 1] > 36))
        print_ = ndi.binary_dilation(print_, iterations=2) & head & ~protect & (ch > 13)
        paint(lab, print_, head & ~print_ & ~protect, pos)
        print("  print on the head: %d" % print_.sum())
    if k == "mole":
        head = hit & (y > .98) & (y < 1.18) & (z > -.05) & (z < .13) & (x > .1)
        red = head & (lab[..., 1] > 12)
        red = ndi.binary_dilation(red, iterations=2) & head & ~protect
        paint(lab, red, head & ~red & ~protect & (lab[..., 1] < 11), pos)
        print("  smudge: %d" % red.sum())
    lab, a, b = clean(lab, pos, nor, hit, patch_edge(uv, tri, v, hit), protect)
    print("  %s: %d edge texels and %d chips of %d" % (k, a, b, hit.sum()))
    lab = G.spread(lab, hit)
    for px, py in G.PX[k]:     # the plain texels the hats and glasses take their color from stay as they were
        w = np.s_[max(py - 1, 0):py + 2, max(px - 1, 0):px + 2]
        lab[w] = lab0[w]
    ms = C.masks(k, lab)
    if k == "bird":            # worn coat edges are pale paint: they follow the coat, softly
        near = C.blur(ms["coat"], 5)
        rim = ms["keep"] * np.clip((near - .15) / .2, 0, 1) * (lab[..., 0] > 40) * (hit & (y < 1.4) & (np.abs(lab[..., 2]) < 22))
        ms["coat"] = ms["coat"] + rim; ms["keep"] = ms["keep"] - rim
    save(lab, k, 0)
    for i, look in enumerate(C.LOOKS[k]):
        out = lab.copy()
        for reg, tgt in look.items():
            ref = np.array(C.REGIONS[k][reg][0], float)
            tgt = np.array(tgt, float) * [1, C.CHROMA, C.CHROMA]
            f = np.array([np.clip(tgt[0] / ref[0], .6, 1.15), .6, .6])
            dif = lab - ref
            if k == "bird" and reg == "coat": dif[..., 0] = np.where(dif[..., 0] > 8, 8 + (dif[..., 0] - 8) * .35, dif[..., 0])
            out += ms[reg][..., None] * (tgt + dif * f - lab)
        out[..., 0] = np.clip(out[..., 0], 2, 96)
        save(out, k, i + 1)


def paint(lab, bad, src, pos):
    t = cKDTree(pos[src]); _, i = t.query(pos[bad], 24)
    lab[bad] = np.median(lab[src][i], 1) + [0, 0, 0]


def save(lab, k, i):
    Image.fromarray(np.uint8(np.round(C.to_rgb(lab)))).save(os.path.join(C.CIT, "looks", "g754_cit_%s_%d.webp" % (k, i)), quality=94, method=6)


# ------------------------------------------------------------------ eyes
# painted at 512 px a pupil is 10 to 25 texels across and its edge is a staircase. Round ones are laid on the eyeball instead:
# kind -> center (x of one side, y), then discs from the bottom up: (radius x, radius y, what it is colored like)
EYES = {
    "frog": ((.1397, 1.398), [(.0248, .0248, "pupil")]),
    "bird": ((.0552, 1.6485), [(.0128, .0198, "pupil")]),
    "mole": ((.0769, 1.2065), [(.0168, .0168, "iris"), (.0118, .0118, "pupil")]),
    "goat": ((.0584, 1.5042), [(.0222, .0222, "iris"), (.0122, .0122, "pupil")]),
}
GLINT = {"frog": .0052, "bird": .0032, "mole": .0032, "goat": .0032}
SEG, RINGS = 24, 3


def hit_body(o, d, v, tri, nor):
    a, b, c = v[tri[:, 0]], v[tri[:, 1]], v[tri[:, 2]]
    e1, e2 = b - a, c - a
    p = np.cross(d, e2); det = (e1 * p).sum(1)
    with np.errstate(all="ignore"):
        s = o - a; u = (s * p).sum(1) / det
        q = np.cross(s, e1); w = q @ d / det; t = (e2 * q).sum(1) / det
        n = nor[tri[:, 0]] * (1 - u - w)[:, None] + nor[tri[:, 1]] * u[:, None] + nor[tri[:, 2]] * w[:, None]
        ok = (np.abs(det) > 1e-14) & (u >= -1e-4) & (w >= -1e-4) & (u + w <= 1.0001) & (t > 0) & (n @ -d > .15)
    if not ok.any(): return None
    i = np.nonzero(ok)[0][np.argmin(t[ok])]
    return o + d * t[i], n[i] / np.linalg.norm(n[i]), tri[i], (1 - u[i] - w[i], u[i], w[i])


def discs(d, k):
    v, n, _, uv, tri = G.load(d, k)
    A, hit = G.raster(uv, tri, np.hstack([v, n]), S)
    lab = C.to_lab(np.asarray(Image.open(os.path.join(C.CIT, "looks", "g754_cit_%s_0.webp" % k)).convert("RGB"), float))
    flat = sum(ndi.generic_filter(lab[..., i], np.ptp, 3) for i in range(3))      # how plain the 3 x 3 texels round it are
    (ex, ey), layers = EYES[k]
    pos = A[..., :3]
    eye = hit & (np.hypot(np.abs(pos[..., 0]) - ex, pos[..., 1] - ey) < .034) & (pos[..., 2] > .05 if k != "mole" else pos[..., 2] > .1)
    want = {"pupil": (4, 0, 0), "white": (93, 0, 6), "iris": (28, 22, 26) if k == "mole" else (66, 8, 62)}
    def texel(what, where):
        c = np.linalg.norm(lab - want[what], axis=-1) + flat * .6 + ~where * 1e6
        y, x = np.unravel_index(np.argmin(c), c.shape); print("   ", k, what, (x, y), lab[y, x].round()); return (x + .5) / S, (y + .5) / S
    V, N_, U, I, WI, WW = [], [], [], [], [], []
    for side in (-1, 1):
        m = eye & (pos[..., 0] * side > 0) & (np.hypot(pos[..., 0] - side * ex, pos[..., 1] - ey) < .007)
        nm = G.unit(np.median(A[..., 3:6][m], 0)); z = np.median(pos[..., 2][m])
        up = G.unit(np.array([0, 1, 0]) - nm * nm[1]); right = np.cross(up, nm)
        c = np.array([side * ex, ey, z])
        g = GLINT[k]
        todo = [(rx, ry, w, 0, 0) for rx, ry, w in layers] + [(g, g, "white", -layers[-1][0] * .36, layers[-1][1] * .4)]
        for li, (rx, ry, w, ox, oy) in enumerate(todo):
            t = texel(w, eye if w != "white" or k in ("frog", "mole") else hit); lift = .0008 + .0006 * li
            base = len(V)
            pts = [(0, 0)] + [(np.cos(a) * r / RINGS, np.sin(a) * r / RINGS) for r in range(1, RINGS + 1) for a in np.arange(SEG) * G.TAU / SEG]
            for x, y in pts:
                q = c + right * (x * rx + ox) + up * (y * ry + oy) + nm * .03
                h = hit_body(q, -nm, v, tri, n)
                if h is None: raise SystemExit("no eyeball under %s %s" % (k, (x, y)))
                V.append(h[0] + h[1] * lift); N_.append(h[1]); U.append(t); WI.append(h[2]); WW.append(h[3])
            f = []
            for i in range(SEG):
                j = (i + 1) % SEG
                f.append((0, 1 + i, 1 + j))
                for r in range(RINGS - 1):
                    a, b = 1 + r * SEG, 1 + (r + 1) * SEG
                    f += [(a + i, b + i, b + j), (a + i, b + j, a + j)]
            for a, b, e in f:
                a, b, e = a + base, b + base, e + base
                fn = np.cross(V[b] - V[a], V[e] - V[a])
                I += [a, e, b] if fn @ nm > 0 else [a, b, e]         # Godot's front faces are clockwise
    nums = lambda a, f: ", ".join(f % x for x in np.ravel(a))
    return '\t"cit_%s": {v = [%s],\n\t\tn = [%s],\n\t\tuv = [%s],\n\t\ti = [%s],\n\t\tat = [%s],\n\t\tpart = [%s]},\n' % (k, nums(V, "%.5f"), nums(N_, "%.3f"), nums(U, "%.6f"), nums(I, "%d"), nums(WI, "%d"), nums(WW, "%.2f"))


def eyes_out(d):
    s = "extends RefCounted\n## g754: the citizens' pupils, irises and glints, laid on their eyeballs. Written by art/citizens/g754.py; don't edit.\nconst EYES := {\n"
    s += "".join(discs(d, k) for k in EYES) + "}\n"
    open(os.path.join(C.CIT, "..", "..", "scripts", "level", "g754", "g754_eyes.gd"), "w").write(s)


if __name__ == "__main__":
    for s in ([sys.argv[2]] if len(sys.argv) > 2 else list(C.REGIONS)):
        print(s); bake(sys.argv[1], s)
    eyes_out(sys.argv[1])
