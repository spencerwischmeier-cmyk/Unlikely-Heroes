"""g846: Dodger's shell and eyelids sharp at arm's length, worked out from his own texture set (nothing is generated or bought).
(looks/ stays out of the web build.) Starts from g649's finish (importing it writes g649's own three textures again, the same bytes) and redoes what was soft:
the paint's edges, chips and panel gaps at twice the size, the belly's dirt, the brushing of the dark metal, the antenna's cap; and a set for the lids.
Run: python3 art/dodger846.py  ->  godot/models/citizens/looks/dodger846_{albedo,orm,normal}.png, dodger846_lid_{albedo,orm,normal}.png"""
import numpy as np
from PIL import Image
from scipy import ndimage

import dodger649 as d
from dodger649 import G, NM, P, S, hit, near, noise, step

rng = np.random.default_rng(846)


def flat(v):
    """values on the shell -> the whole map, its gutters filled"""
    return d.full(np.asarray(v, np.float32))


def local(col, w, sigma):
    """the colour of the texels in w round each texel"""
    s = ndimage.gaussian_filter(w.astype(np.float32), sigma) + 1e-5
    mean = col[w].mean(0)
    return np.stack([(ndimage.gaussian_filter(col[..., k] * w, sigma) + 1e-5 * mean[k]) / s for k in range(3)], 2)


def line(v, cells):
    """noise along one axis: v in metres, cells a metre"""
    lat = np.random.default_rng(cells).random(1024)
    q = v * cells + 211.3
    i = np.floor(q).astype(int)
    w = q - i
    w = w * w * (3 - 2 * w)
    return lat[i & 1023] * (1 - w) + lat[i + 1 & 1023] * w


a, bulb, broad, scr = d.a, d.bulb, d.broad, d.scr
lum = a.mean(1)
sat = a.max(1) - a.min(1)
grit = noise(P, 260) * .6 + noise(P, 620) * .4                        # what breaks up an edge, 2 to 4 mm
painted = d.pm > .5
bare = (d.around > .45)[hit]                                          # near paint: a dark mark here is a chip or a gap, not a metal part

# --- paint, chip, metal: one side or the other of an edge about a texel wide
paint = step(.44, .56, np.maximum(lum, step(.24, .36, sat)) + .16 * (grit - .5) * bare) * ~bulb
orange = step(.28, .36, sat + .10 * (grit - .5)) * ~bulb
chip = (1 - paint) * bare * ~bulb
metal = (1 - paint) * ~bare * ~bulb

A = d.A
AL, AS = A.mean(2), A.max(2) - A.min(2)
B = flat(bulb) > .5
cream = local(A, (AL > .80) & (AS < .2), 22)[hit]
red = local(A, (AS > .45) & ~B, 22)[hit]
coat = cream * (1 - orange[:, None]) + red * orange[:, None]
own = np.clip(lum / np.maximum(coat.mean(1), .05), .6, 1.1)
coat = coat * (1 + .35 * (own - 1))[:, None]                          # a third of the painted shading stays

pm = flat(paint * ~bulb)
rim = (step(.08, .5, ndimage.gaussian_filter(1 - pm, 3)) * pm * (d.around > .45))[hit]

# --- dirt: as g649's, but the belly gets dust that thickens downwards and fine spatter instead of large soft clouds
rr = np.hypot(P[:, 0], P[:, 1])
ring = (1 - step(.262, .325, rr)) * step(.05, .12, P[:, 2]) * step(.23, .25, rr)
axle = (1 - step(.045, .085, np.hypot(P[:, 1] + .1, P[:, 2]))) * step(.2, .3, np.abs(P[:, 0]))
pod = np.abs(P[:, 0]) > .39
soot = (1 - step(-.235, -.14 + .05 * broad, P[:, 1])) * pod
belly = step(-.05, -.40, P[:, 1]) * ~pod
spat = step(.70, .80, noise(P, 150)) * step(.45, .65, noise(P, 21))
dirt = np.clip(.75 * ring * (.6 + .5 * broad) + .7 * axle + belly * (.30 + .10 * grit + .45 * spat) + .8 * soot * (.5 + broad) + .45 * rim, 0, 1) * paint
c = coat * (1 + .05 * (broad - .5))[:, None]
c = c * (1 - .42 * dirt[:, None]) + np.array([.30, .22, .15]) * (.23 * dirt)[:, None]
c = c * (1 - .5 * scr[:, None]) + np.array([.42, .38, .34]) * (.5 * scr)[:, None]

# --- the dark metal: turned on a lathe, so its marks run round the eye's housing, round the pods' collars, along the antenna
eye = (P[:, 2] > .05) & (rr < .30)
along = np.where(eye, np.hypot(rr, P[:, 2] * .6), np.where(pod, P[:, 1], P[:, 1] + P[:, 2] * .3))
turned = line(along, 900) * .6 + line(along, 340) * .4
dark = a * (.94 + .16 * turned)[:, None]
steel = np.array([.20, .19, .18]) * (.8 + .5 * grit)[:, None]
under = np.where(bare[:, None], steel, dark)
c = c * paint[:, None] + under * (1 - paint)[:, None]

# --- the antenna's cap: one orange, without the paler disc and the frosty ring round it
cap = np.median(a[bulb & (sat > .5)], 0)
c = np.where(bulb[:, None], cap * (.97 + .05 * broad)[:, None], c)
c = np.clip(c, 0, 1)

rough = paint * (.42 + .10 * (broad - .5) + .06 * (grit - .5) + .32 * dirt + .12 * scr) + chip * (.42 + .2 * (grit - .5)) + metal * (.40 + .16 * (turned - .5) + .08 * (broad - .5))
rough = np.where(bulb, .30, rough)
met = np.clip(.6 * chip + .4 * metal, 0, 1)
h = -.0007 * chip - .0004 * scr + .00006 * (turned - .5) * metal
H = ndimage.gaussian_filter(flat(h), .6) / d.texel
gy, gx = np.gradient(H)
z = np.maximum(NM[..., 2:3], .2)
calm = 1 - (.85 * flat(bulb) + .55 * flat(metal * eye))[..., None]      # the painted dents there read as blotches
n = np.concatenate([NM[..., :1] / z * calm - np.clip(gx, -1, 1)[..., None], NM[..., 1:2] / z * calm + np.clip(gy, -1, 1)[..., None], np.ones((S, S, 1))], 2)
n /= np.linalg.norm(n, axis=2, keepdims=True)


def save(v, k):
    Image.fromarray((np.clip(v, 0, 1) * 255 + .5).astype(np.uint8)).save(f"{G}/models/citizens/looks/dodger846_{k}.png")


save(flat(c), "albedo")
save(np.stack([np.ones((S, S)), flat(rough), flat(met)], 2), "orm")
save(n * .5 + .5, "normal")

# --- the lids: u round the open edge, v from the lip (rows 0 to 5 of g649's outline) to the top
W, Hh, R, ROWS = 1024, 512, .113, 29.0
uu, vv = np.meshgrid((np.arange(W) + .5) / W * 2 * np.pi, (np.arange(Hh) + .5) / Hh * ROWS)
lat = np.clip((vv - 5) / 24, 0, 1) * np.pi / 2
Q = np.stack([R * np.cos(lat) * np.sin(uu), R * np.sin(lat), R * np.cos(lat) * np.cos(uu)], 2).reshape(-1, 3) + 5
g1, g2, b1 = (noise(Q, f).reshape(Hh, W) for f in (300, 700, 16))
lip = vv < 4.2
low = 1 - step(0, .22, lat)                                           # chips sit along the edge that shuts, few above it
e = noise(Q, 85).reshape(Hh, W) * .7 + g1 * .2 + g2 * .1
chips = step(.772, .790, e + .17 * low) * ~lip
groove = np.zeros_like(lat)
for i in (7, 13):
    groove = np.maximum(groove, 1 - step(.2, .6, np.abs(vv - 5 - i)))
hair = np.zeros_like(lat)
for _ in range(46):                                                   # rubbed by opening and shutting: along the swing
    u0, w, v0, ln = rng.random() * 2 * np.pi, rng.uniform(.0010, .0022), rng.uniform(5, 24), rng.uniform(1.5, 6)
    dist = np.abs((uu - u0 - .02 * (vv - v0) + np.pi) % (2 * np.pi) - np.pi) * np.cos(lat) * R
    hair = np.maximum(hair, (1 - step(.0002, w * .5, dist)) * np.clip(np.minimum(vv - v0 + ln, v0 + ln - vv), 0, 1) * rng.uniform(.2, .7))
hair *= ~lip
base = cream.mean(0) * .86
dust = np.clip(.55 * groove + .35 * low * b1 + .10 * b1, 0, 1)
col = base * (1 + .05 * (b1 - .5))[..., None] * (1 - .42 * dust[..., None]) + np.array([.30, .22, .15]) * (.2 * dust)[..., None]
col = col * (1 - .4 * hair[..., None]) + np.array([.42, .38, .34]) * (.4 * hair)[..., None]
col = col * (1 - chips[..., None]) + np.array([.20, .19, .18]) * (chips * (.8 + .5 * g1))[..., None]
col = np.where(lip[..., None], np.array([.13, .13, .14]) * (.9 + .2 * g1)[..., None], col)      # the lip is its rubber seal
hh = (-.0006 * chips - .0002 * hair) * W / (2 * np.pi * R)
gy, gx = np.gradient(ndimage.gaussian_filter(hh, .6, mode=("nearest", "wrap")))
ln = np.stack([-np.clip(gx, -1, 1), np.clip(gy, -1, 1), np.ones_like(gx)], 2)
ln /= np.linalg.norm(ln, axis=2, keepdims=True)
save(col, "lid_albedo")
save(np.stack([np.ones_like(lat), np.where(lip, .75, .44 + .3 * dust + .06 * (g1 - .5) - .04 * chips), .6 * chips], 2), "lid_orm")
save(ln * .5 + .5, "lid_normal")
print("cream", cream.mean(0).round(3), "cap", cap.round(3), "chips on lids %.3f" % chips.mean(), "paint %.2f chip %.3f metal %.2f" % (paint.mean(), chip.mean(), metal.mean()))
