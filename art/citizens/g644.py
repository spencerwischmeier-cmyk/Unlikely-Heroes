"""g644: bakes the citizens' close-up finish (PC): what each part is made of, from the shapes and paint already there.

For each of the four bodies, two pictures in godot/models/citizens/looks/ that all six outfits share:
  g644_cit_<kind>_normal.png   2048 px normals: the old ones at close499's strength, plus twill, linen, knit, leather, fur,
                          feathers or skin, laid out on the body itself (so it runs on across the texture's patches)
  g644_cit_<kind>_orm.webp 1024 px: small-scale shade in folds (red), roughness (green), metal (blue)
The regions are citlook495.py's. No outside service. From the repo root (numpy, scipy, Pillow, trimesh, embreex):

    godot --headless --path godot -s res://scripts/level/g644/g644_dump.gd -- /tmp/g644
    python3 art/citizens/g644.py /tmp/g644 [kind]
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import citlook495 as C

N, M = 2048, 1024
OUT = os.path.join(C.CIT, "looks")
BASE = .6                   # close499's normal strength; the material uses 1.0 with these files
TAU = np.pi * 2
# plain texels the hats and glasses of citlook495.gd take their color from (PX there): these must stay flat
PX = {"frog": [(155, 510), (218, 278), (286, 307), (453, 331)], "bird": [(217, 144), (0, 298), (392, 97), (437, 244)],
      "mole": [(315, 226), (275, 294), (269, 249)], "goat": [(317, 158), (14, 0), (170, 250), (472, 511)]}


# ---------------------------------------------------------------- patterns: height in meters at points p (n = surface normal)
def noise(p, seed=0):
    """3D gradient noise, about -1..1"""
    i = np.floor(p).astype(np.int64); f = (p - i).astype(np.float32)
    w = f * f * f * (f * (f * 6 - 15) + 10)
    out = np.zeros(len(p), np.float32)
    for c in range(8):
        o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1])
        q = i + o
        h = (q[:, 0] * 73856093 ^ q[:, 1] * 19349663 ^ q[:, 2] * 83492791 ^ seed * 2654435761) & 0xffffffff
        h = (h ^ h >> 15) * 2246822519 & 0xffffffff
        h = (h ^ h >> 13) * 3266489917 & 0xffffffff
        g = np.stack([(h >> s & 1023) / 511.5 - 1 for s in (2, 12, 22)], -1).astype(np.float32)
        d = f - o
        out += (g * d).sum(-1) * np.prod(np.where(o, w, 1 - w), -1)
    return out * 1.5


def faces(p, n, fn):
    """fn(across, down) on the three flat directions, blended by which way the surface faces"""
    w = np.abs(n) ** 8; w /= w.sum(-1, keepdims=True)
    return w[:, 0] * fn(p[:, 2], p[:, 1]) + w[:, 1] * fn(p[:, 0], p[:, 2]) + w[:, 2] * fn(p[:, 0], p[:, 1])


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def twill(s, h):            # denim and work cloth: slanted ribs broken by the cross thread
    def f(u, v):
        d = (u + v * .75) / s
        return h * (np.sin(TAU * d) * .7 + np.sin(TAU * (u - v * 1.3) / s) * .35)
    return lambda p, n: faces(p, n, f) + h * .8 * noise(p / .035, 3)


def linen(s, h):            # plain over-and-under weave
    def f(u, v):
        a, b = np.sin(np.pi * u / s), np.sin(np.pi * v / s)
        return h * np.where((np.floor(u / s) + np.floor(v / s)) % 2 > 0, np.abs(a) * (1 - .5 * np.abs(b)), np.abs(b) * (1 - .5 * np.abs(a)))
    def g(p, n):
        return faces(p, n, f) + h * 1.5 * noise(p / .03, 5)
    return g




def knit(s, h):             # rows of V stitches
    def f(u, v):
        x = np.abs(u / s - np.floor(u / s) - .5) * 2
        return h * (np.cos(np.pi * x) * -.6 * (1 - x) - x ** 6 * .8 + .5 * np.sin(TAU * (v / (s * .8) - x * .75)))
    return lambda p, n: faces(p, n, f)


def fur(l, w, h):           # strands that run down the body and back over the head
    def g(p, n):
        up = np.clip((np.abs(n[:, 1]) - .55) / .3, 0, 1)
        q = p + .006 * np.stack([noise(p / .035, k) for k in (11, 12, 13)], -1)
        a = noise(q / [w, l, w], 14) + .55 * noise(q / [w * .5, l * .6, w * .5], 15)
        b = noise(q / [w, w, l], 14) + .55 * noise(q / [w * .5, w * .5, l * .6], 15)
        return h * (a * (1 - up) + b * up + 1.2 * noise(p / .03, 16))
    return g


def feather(s, h):          # overlapping rows, each with a middle quill and fine barbs
    def f(u, v):
        v = -v
        best = np.full(len(u), -1e9, np.float32)
        for k in (0, 1):
            r = np.floor(v / s) + k
            x = u / s + .5 * (r % 2); x = x - np.floor(x) - .5
            y = v / s - r + 1                                    # 0 at the root, about 1.4 at the tip
            inside = y < 1.45 - 2.2 * x * x
            z = .55 * y - k * .5 + .10 * np.sin(TAU * (y * 1.0 - np.abs(x)) * 5) * sm(.02, .1, np.abs(x)) - .3 * x * x
            best = np.maximum(best, np.where(inside, z, -1e9))
        return h * np.where(best < -1e8, 0, best)
    return lambda p, n: faces(p + .003 * np.stack([noise(p / .04, k) for k in (21, 22, 23)], -1), n, f)


def pebble(s, h):           # frog skin: soft bumps of two sizes
    return lambda p, n: h * (np.maximum(noise(p / s, 31) + .1, 0) ** 1.5 + .22 * noise(p / (s * .4), 32))


def leather(s, h):          # fine grain and a few creases
    return lambda p, n: h * (noise(p / s, 41) * .6 - 1.4 * np.exp(-(noise(p / (s * 4), 42) / .09) ** 2) + .4 * noise(p / (s * .5), 43))


def scaly(s, h):            # bird legs
    return lambda p, n: h * np.abs(np.sin(np.pi * p[:, 1] / s)) ** .5


ARM = {"frog": .36, "bird": .22, "mole": .33, "goat": .24}

# part -> (pattern, roughness, how much of the old roughness's variation stays)
PARTS = {
    "frog": {"skin": (pebble(.021, .0011), .44, .5), "overalls": (twill(.0068, .00022), .86, .3), "cap": (knit(.011, .0007), .95, .2),
             "shirt": (linen(.0062, .00013), .9, .3), "leather": (leather(.008, .0003), .5, .6)},
    "bird": {"skin": (feather(.021, .0022), .72, .4), "coat": (twill(.0062, .00022), .84, .3), "scarf": (knit(.012, .0009), .95, .2),
             "legs": (scaly(.011, .0006), .6, .5), "leather": (None, .45, .6), "beak": (None, .34, .5)},
    "mole": {"skin": (fur(.03, .0036, .0005), .8, .3), "shirt": (linen(.0062, .00013), .9, .3), "apron": (twill(.0085, .0003), .88, .3),
             "leather": (leather(.008, .0003), .5, .6), "pink": (pebble(.012, .00025), .55, .5), "nose": (pebble(.009, .00022), .3, .4)},
    "goat": {"skin": (fur(.035, .004, .0006), .82, .3), "leaf": (linen(.0062, .00012), .8, .3), "flower": (linen(.0062, .00012), .8, .3),
             "shorts": (twill(.0068, .00024), .87, .3), "leather": (leather(.008, .0003), .52, .6), "horn": (None, .5, .7),
             "face": (fur(.035, .004, .0005), .75, .4), "hands": (pebble(.012, .00025), .6, .4), "vest": (linen(.0062, .00013), .92, .3),
             "pack": (linen(.006, .0003), .74, .3), "socks": (knit(.008, .0006), .96, .2)},
}


def split(k, ms, pos, lab):
    """citlook495's "keep" is everything that never changes color; here it matters what that is"""
    x, y, z = np.abs(pos[..., 0]), pos[..., 1], pos[..., 2]
    L = lab[..., 0]
    def take(name, where, regs):
        ms[name] = np.zeros_like(L, np.float32)
        for r in regs:
            ms[name] = ms[name] + ms[r] * where; ms[r] = ms[r] * ~where
    keep = ["leather"]
    if k == "bird":
        take("beak", (y > 1.48) & (y < 1.7) & (z > .1), ["scarf", "leather", "legs"])
    elif k == "mole":
        red = (lab[..., 1] > 12) & (y > .15)
        take("nose", red & (z > .22) & (y > .95), keep)
        take("pink", red, keep)
    elif k == "goat":
        take("horn", y > 1.47, keep)
        take("face", (y > 1.27) & (z > -.12), keep)
        take("hands", x > .3, keep)
        take("vest", (y > .7) & (L > 70), keep)
        take("pack", y > .6, keep)
        take("socks", (y > .19) & (y < .36) & (np.hypot(lab[..., 1], lab[..., 2]) < 9), keep)


def up(a, n):
    return ndi.zoom(np.asarray(a, np.float32), n / a.shape[0], order=1, mode="nearest", grid_mode=True)


def load(d, k):
    g = lambda part, t, c: np.fromfile(os.path.join(d, "cit_%s_%s.bin" % (k, part)), t).reshape(-1, c)
    return g("v", "<f4", 3), g("n", "<f4", 3), g("t", "<f4", 4), g("uv", "<f4", 2), g("i", "<i4", 3)


def save(a, path):
    """lossless; normals are rounded to every third step (under a degree), which keeps the file a third smaller"""
    a = np.clip(np.round(a), 0, 255)
    if path.endswith("_normal.webp"):
        a[..., :2] = np.clip(128 + np.round((a[..., :2] - 128) / 3) * 3, 0, 255)
    Image.fromarray(np.uint8(a)).save(path, lossless=True, quality=100, method=6)


def raster(uv, tri, attrs, size):
    """interpolates the points' attributes over the texture"""
    out = np.zeros((size, size, attrs.shape[1]), np.float32); hit = np.zeros((size, size), bool)
    P = uv * size - .5
    for t in tri:
        a, b, c = P[t]
        x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int), size - 1)
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if x1 < x0 or y1 < y0 or abs(det) < 1e-9: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det
        w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det
        w0 = 1 - w1 - w2
        m = (w0 >= -.001) & (w1 >= -.001) & (w2 >= -.001)
        out[Y[m], X[m]] = w0[m][:, None] * attrs[t[0]] + w1[m][:, None] * attrs[t[1]] + w2[m][:, None] * attrs[t[2]]
        hit[Y[m], X[m]] = True
    return out, hit


def spread(a, hit):         # paint runs on past the patch edges, so mipmaps don't pull in blanks
    i = ndi.distance_transform_edt(~hit, return_distances=False, return_indices=True)
    return a[i[0], i[1]]


def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def shade(v, tri, pos, nor, hit, rays=32, reach=.10):
    """how open each point is to the space within `reach` (folds, collars, under hat brims)"""
    import trimesh
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    ri = RayMeshIntersector(trimesh.Trimesh(v, tri, process=False))
    P, D = pos[hit], unit(nor[hit])
    rng = np.random.default_rng(644)
    occ = np.zeros(len(P), np.float32)
    for k in range(rays):
        r = unit(rng.normal(size=P.shape)); d = unit(D * 1.02 + r)       # more rays straight out, as light counts
        o = P + D * .004
        loc, ray, _ = ri.intersects_location(o, d, multiple_hits=False)
        occ[ray] += np.clip(1 - np.linalg.norm(loc - o[ray], axis=-1) / reach, 0, 1)
    out = np.ones(hit.shape, np.float32); out[hit] = 1 - occ / rays
    wt = ndi.gaussian_filter(hit.astype(np.float32), 1.1)
    return np.where(hit, ndi.gaussian_filter(out * hit, 1.1) / np.maximum(wt, 1e-6), 1)


def eyes(kind, lab, pos):
    """painted eyes: 0..1 mask at 512 px. Pupils are the only near-black paint on the face, whites the only near-white."""
    head = {"frog": 1.15, "bird": 1.35, "mole": .85, "goat": 1.2}[kind]
    L, ch = lab[..., 0], np.hypot(lab[..., 1], lab[..., 2])
    face = (pos[..., 1] > head) & (pos[..., 2] > 0)
    if kind == "goat":
        m = face & (lab[..., 2] > 40) & (L > 60)
        m = ndi.binary_dilation(m, iterations=3) & face & (m | (L < 30) | (lab[..., 2] > 30))
    elif kind == "frog":
        m = face & (L > 78) & (ch < 16)
        m |= ndi.binary_dilation(m, iterations=7) & (L < 22) & (ch < 9)
    else:
        m = face & (((L < 14) & (ch < 7)) | ((L > 86) & (ch < 8)))
    m = ndi.binary_opening(m, iterations=1)
    return ndi.gaussian_filter(ndi.binary_dilation(m).astype(np.float32), .7)


def bake(d, k):
    v, n, t, uv, tri = load(d, k)
    A, hit = raster(uv, tri, np.hstack([v, n, t]), N)
    A = spread(A, hit)
    pos, nor = A[..., :3], unit(A[..., 3:6])
    tan = unit(A[..., 6:9] - nor * (A[..., 6:9] * nor).sum(-1, keepdims=True))
    bit = np.cross(nor, tan) * np.sign(A[..., 9:10])
    pic = lambda i: np.asarray(Image.open(os.path.join(C.CIT, "cit_%s_%s.png" % (k, i))).convert("RGB"), np.float32)
    lab = C.to_lab(pic("0_Image_0").astype(float))
    mr, old = pic("1_Image_1") / 255, pic("5_normal") / 127.5 - 1
    ms = C.masks(k, lab)
    ms["leather"] = ms.pop("keep")
    split(k, ms, pos[2::4, 2::4], lab)
    eye = eyes(k, lab, pos[2::4, 2::4])
    for r in ms: ms[r] = ms[r] * (1 - eye)
    metal = np.clip(mr[..., 2] * 3, 0, 1)
    sx, sy = up(old[..., 0], N) * BASE, up(old[..., 1], N) * BASE
    e2 = np.clip(up(eye, N), 0, 1)
    sx *= 1 - e2; sy *= 1 - e2
    rough = np.zeros((512, 512), np.float32)
    g = mr[..., 1]
    P, NN, T, B = (a.reshape(-1, 3) for a in (pos, nor, tan, bit))
    eps = .0004
    # the bodies stand with their arms out at 48 degrees: there, 'down the body' means along the arm
    arm = np.abs(P[:, 0]) > ARM[k]
    side = np.sign(P[:, 0])
    def turn(a, i):
        a = a[i].copy(); f = arm[i]
        sx_ = side[i][f]
        a[f] = np.stack([a[f, 0] * .67 * sx_ + a[f, 1] * .743, a[f, 1] * .67 - a[f, 0] * sx_ * .743, a[f, 2]], -1)
        return a
    for r, (pat, ro, keep) in PARTS[k].items():
        m = ms[r]
        mean = (g * m).sum() / max(m.sum(), 1)
        rough += m * (ro + (g - mean) * keep)
        print("  %-9s %4.1f %%  roughness %.2f -> %.2f" % (r, m.mean() * 100, mean, ro))
        if pat is None: continue
        w = np.clip(up(m * (1 - metal if r in ("leather", "horn", "pack") else 1), N), 0, 1).ravel()
        sel = np.nonzero(w > .02)[0]
        for part in np.array_split(sel, max(1, len(sel) // 400000)):
            p, q, tt, bb = (turn(a, part) for a in (P, NN, T, B))
            h0 = pat(p, q)
            dx = (pat(p + tt * eps, q) - h0) / eps; dy = (pat(p + bb * eps, q) - h0) / eps
            sx.reshape(-1)[part] -= np.clip(dx, -.8, .8) * w[part]; sy.reshape(-1)[part] -= np.clip(dy, -.8, .8) * w[part]
    rough = rough * (1 - metal) + g * metal
    rough = rough * (1 - np.clip(eye, 0, 1)) + .07 * eye
    s = np.sqrt(np.maximum(1, sx * sx + sy * sy) * 1.0)
    nx, ny = np.where(s > .95, sx / s * .95, sx), np.where(s > .95, sy / s * .95, sy)
    for x, y in PX[k]:
        cx, cy = int((x + .5) * N / 512), int((y + .5) * N / 512)
        nx[max(cy - 2, 0):cy + 2, max(cx - 2, 0):cx + 2] = 0; ny[max(cy - 2, 0):cy + 2, max(cx - 2, 0):cx + 2] = 0
    off = ndi.distance_transform_edt(~hit) > 24          # nothing samples this far from a patch; plain keeps the file small
    nx[off] = 0; ny[off] = 0
    img = np.stack([nx * 127.5 + 127.5, ny * 127.5 + 127.5, np.full_like(nx, 255)], -1)
    save(img, os.path.join(OUT, "g644_cit_%s_normal.webp" % k))
    B5, h5 = raster(uv, tri, np.hstack([v, n]), 512)
    ao = spread(shade(v, tri, B5[..., :3], B5[..., 3:], h5), h5)
    print("  shade: mean %.2f, darkest %.2f; eyes %d px" % (ao[h5].mean(), ao[h5].min(), (eye > .5).sum()))
    orm = np.stack([up(a, M) for a in (ao, np.clip(rough, .05, 1), np.where(metal > .15, mr[..., 2], 0))], -1)
    save(orm * 255, os.path.join(OUT, "g644_cit_%s_orm.webp" % k))


if __name__ == "__main__":
    for s in ([sys.argv[2]] if len(sys.argv) > 2 else list(PARTS)):
        print(s); bake(sys.argv[1], s)
