"""g649: a worn finish for Dodger's shell, worked out from his own texture set (nothing is generated or bought).
Every texel is placed on the shell (models/chars/dodger_body.glb), so wear runs across the cuts of the texture map without seams.
Run: python3 art/dodger649.py  ->  godot/textures/dodger649_{albedo,orm,normal}.png   (needs numpy, pillow, scipy)"""
import json
import os
import struct

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
G = os.path.join(HERE, "..", "godot")
S = 2048                    # working size; albedo is saved at half of it
rng = np.random.default_rng(649)


def model():
    d = open(G + "/models/chars/dodger_body.glb", "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    b = d[28 + n:]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        k = {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        t = {5126: np.float32, 5123: np.uint16}[a["componentType"]]
        return np.frombuffer(b, t, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    return acc(0), acc(1), acc(2), acc(3).reshape(-1, 3).astype(int)


def raster(P, N, UV, IX):
    pos = np.zeros((S, S, 3), np.float32)
    nor = np.zeros((S, S, 3), np.float32)
    hit = np.zeros((S, S), bool)
    px = UV * S - 0.5
    for t in IX:
        a, b, c = px[t]
        lo = np.maximum(np.floor(px[t].min(0)).astype(int), 0)
        hi = np.minimum(np.ceil(px[t].max(0)).astype(int), S - 1)
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if (hi < lo).any() or abs(den) < 1e-9:
            continue
        ys, xs = np.mgrid[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1]
        u = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / den
        v = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / den
        w = 1 - u - v
        m = (u > -.02) & (v > -.02) & (w > -.02)
        B = np.stack([u[m], v[m], w[m]], 1).astype(np.float32)
        pos[ys[m], xs[m]] = B @ P[t]
        nor[ys[m], xs[m]] = B @ N[t]
        hit[ys[m], xs[m]] = True
    return pos, nor, hit


LAT = rng.random((64, 64, 64), np.float32)


def noise(p, f):
    """value noise 0..1 at points p (metres), f cells a metre"""
    q = p * f + 31.7
    i = np.floor(q).astype(int)
    w = (q - i).astype(np.float32)
    w = w * w * (3 - 2 * w)
    out = np.zeros(len(p), np.float32)
    for k in range(8):
        o = np.array([k & 1, k >> 1 & 1, k >> 2])
        c = (i + o) & 63
        out += LAT[c[:, 0], c[:, 1], c[:, 2]] * np.prod(np.where(o, w, 1 - w), axis=1)
    return out


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def img(k):
    return np.asarray(Image.open(f"{G}/models/chars/dodger_body_{k}.png").convert("RGB").resize((S, S), Image.BICUBIC), np.float32) / 255


pos, nor, hit = raster(*model())
near = ndimage.distance_transform_edt(~hit, return_distances=False, return_indices=True)
P = pos[hit]
A, R, NM = img("0_Image_0"), img("1_Image_1")[..., 1], img("2_normal") * 2 - 1
a = A[hit]
lum = a.mean(1)
sat = a.max(1) - a.min(1)
bulb = (P[:, 1] > .36) & (sat > .25)
paint = np.maximum(step(.62, .74, lum), step(.3, .42, sat)) * ~bulb          # cream or orange paint
pm = np.zeros((S, S), np.float32)
pm[hit] = paint
pm = pm[tuple(near)]
around = ndimage.uniform_filter(pm, 41)                       # how much of the neighbourhood is painted
core = ndimage.gaussian_filter(pm, 1.2)
chip = ((1 - core) * step(.45, .7, around))[hit]              # a dark mark in the paint: bare metal
rim = (step(.15, .5, ndimage.gaussian_filter(1 - pm, 4)) * pm * step(.45, .7, around))[hit]      # the paint round it
metal = (1 - paint) * ~bulb

broad = noise(P, 5) * .55 + noise(P, 13) * .45
fine = noise(P, 70) * .5 + noise(P, 170) * .5
# hairline scratches: short straight marks between two points near each other on the shell
scr = np.zeros(len(P), np.float32)
pts = P[rng.integers(0, len(P), 240)]
for p in pts:
    d = rng.normal(size=3)
    q = p + d / np.linalg.norm(d) * rng.uniform(.02, .09)
    k = np.flatnonzero(np.abs(P - (p + q) / 2).max(1) < .05)
    if len(k) == 0:
        continue
    e = q - p
    t = np.clip((P[k] - p) @ e / (e @ e), 0, 1)
    dist = np.linalg.norm(P[k] - p - t[:, None] * e, axis=1)
    scr[k] = np.maximum(scr[k], (1 - step(.0004, .0011, dist)) * np.sin(np.pi * np.clip(t, .04, .96)) * rng.uniform(.35, 1))
scr *= paint
# dirt: round the eye's housing, round the pods' axles, on the belly, and soot above the nozzles
rr = np.hypot(P[:, 0], P[:, 1])
ring = (1 - step(.262, .325, rr)) * step(.05, .12, P[:, 2]) * step(.23, .25, rr)
axle = (1 - step(.045, .085, np.hypot(P[:, 1] + .1, P[:, 2]))) * step(.2, .3, np.abs(P[:, 0]))
belly = step(-.1, -.36, P[:, 1]) * (np.abs(P[:, 0]) < .39)
pod = np.abs(P[:, 0]) > .39
soot = (1 - step(-.235, -.14 + .05 * broad, P[:, 1])) * pod
streak = step(.5, .78, noise(P * [1, .12, 1], 46) * .6 + broad * .4) * step(.33, -.1, P[:, 1])
dirt = np.clip(.75 * ring * (.5 + broad) + .7 * axle + .4 * belly * (.7 + .3 * broad) + .4 * streak + .8 * soot * (.5 + broad) + .35 * rim, 0, 1) * paint

# albedo: the painting keeps its colours; dirt, a paler lip round chips, bright scratches down to primer
c = a.copy()
c *= (1 + .07 * (broad - .5) * paint)[:, None]
c = c * (1 - .42 * dirt[:, None]) + np.array([.30, .22, .15]) * (.42 * dirt * .55)[:, None]
c *= (1 + .10 * rim * (1 - dirt))[:, None]
c = c * (1 - .5 * scr[:, None]) + np.array([.42, .38, .34]) * (.5 * scr)[:, None]
steel = np.array([.27, .25, .235])
c = c * (1 - .45 * chip[:, None]) + steel * (.45 * chip * (.8 + .5 * fine))[:, None]
c = c * (1 + .3 * metal * (1 - chip) * fine)[:, None] + (metal * (1 - chip) * .01 * broad)[:, None] * np.array([1.2, 1, .8])      # the dark metal shows its brushing
c = np.clip(c, 0, 1)
# roughness: satin paint, duller where dirty, polished patches; brushed dark metal
rough = paint * (.40 + .16 * (broad - .5) + .10 * (fine - .5) + .34 * dirt + .12 * scr) + (1 - paint) * (.42 + .28 * (broad - .5) + .22 * (fine - .5))
rough = np.where(bulb, .25, rough)
met = np.clip(np.maximum(.4 * metal, .6 * chip), 0, 1)
# relief in metres: chips lie under the paint, scratches cut it, the paint has a slight orange peel
h = -.0009 * chip - .0005 * scr + .00012 * (fine - .5) * paint + .00018 * (fine - .5) * metal


def full(v):
    o = np.zeros((S, S) + v.shape[1:], np.float32)
    o[hit] = v
    return o[tuple(near)]


P0, _, UV, IX = model()
e1, e2 = P0[IX[:, 1]] - P0[IX[:, 0]], P0[IX[:, 2]] - P0[IX[:, 0]]
u1, u2 = (UV[IX[:, 1]] - UV[IX[:, 0]]) * S, (UV[IX[:, 2]] - UV[IX[:, 0]]) * S
texel = np.sqrt(np.linalg.norm(np.cross(e1, e2), axis=1).sum() / np.abs(u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]).sum())
H = ndimage.gaussian_filter(full(h), .7) / texel
gy, gx = np.gradient(H)
z = np.maximum(NM[..., 2:3], .2)
n = np.concatenate([NM[..., :1] / z - np.clip(gx, -1, 1)[..., None], NM[..., 1:2] / z + np.clip(gy, -1, 1)[..., None], np.ones((S, S, 1))], 2)
n /= np.linalg.norm(n, axis=2, keepdims=True)


def save(v, k, size):
    im = Image.fromarray((np.clip(v, 0, 1) * 255 + .5).astype(np.uint8))
    im.resize((size, size), Image.BOX).save(f"{G}/textures/dodger649_{k}.png")


save(full(c), "albedo", S // 2)
save(np.stack([np.ones((S, S)), full(rough), full(met)], 2), "orm", S // 2)
save(n * .5 + .5, "normal", S // 2)
print("texel %.2f mm, paint %.2f, chips %.3f, mean colour before %s after %s" % (texel * 1000, paint.mean(), chip.mean(), a.mean(0).round(3), c.mean(0).round(3)))
