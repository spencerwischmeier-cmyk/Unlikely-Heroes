"""g645: bakes the bots' close-up finish (PC) from the paint and shape already there, as art/citizens/g644.py does for citizens.

For the roller (also the Plated Roller), the work crew bot (also the Crew Chief), the hornet and (g753) the Crane Bot, in godot/models/citizens/looks/
(web/build.sh leaves that folder out):
  g645_<kind>_normal.webp 2048 px: the old normals plus paint that stands proud where it has chipped off, a sprayed surface,
                         shallow dents, scratches, cast grain on the dark plates and a brushed look on bare metal
  g645_steel_*.webp       512 px, repeating: plain beaten steel for the Plated Roller's plates
  g645_<kind>_orm.webp    1024 px: shade in seams (red), roughness (green: smooth paint with grime and scuffs, rough castings),
                         metal (blue, unchanged)
Colors and metal are untouched, so the bots keep their brightness against the scenery (sil286). From the repo root:

    godot --headless --path godot -s res://scripts/level/g645/g645_dump.gd -- /tmp/g645
    python3 art/enemies/g645.py /tmp/g645 [kind]
"""
import io
import json
import os
import struct
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
sys.path.insert(0, os.path.join(ROOT, "art", "citizens"))
from g644 import noise, raster, save, shade, sm, spread, unit, up, C

N, M = 2048, 1024
KINDS = {"roller": 2, "crew_roller": 2, "hornet": 3, "crane_base": 1, "crane_cab": 1, "crane_magnet": 1}
SCALE = {"crane_base": 2.4, "crane_cab": 2., "crane_magnet": 2.}      # g753: bigger machines, seen from further off: dents and scratches this much bigger
SMALL = {"crane_magnet": 2}                                          # normals saved this much smaller
CHIP = .0011                # how thick the paint is, in meters


def pictures(k):
    d = open(os.path.join(ROOT, "godot", "models", "chars" if k.startswith("crane_") else "", k + ".glb"), "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n]); b = d[28 + n:]
    out = []
    for i in (1, 2, 0):     # color, metal and roughness, normal
        v = j["bufferViews"][j["images"][i]["bufferView"]]; o = v.get("byteOffset", 0)
        out.append(np.asarray(Image.open(io.BytesIO(b[o:o + v["byteLength"]])).convert("RGB"), np.float32))
    return out


def chips(pic, p, ao, hit):
    """g753, the Crane Bot's chassis: chips, scuffs and grime painted into broad clean panels, like the ones on his jib and legs"""
    f = lambda c, seed: noise(p / c, seed).reshape(N, N)
    col = np.stack([up(pic[..., i], N) for i in range(3)], -1)
    lab = C.to_lab(col.astype(float)); paint = np.clip((np.hypot(lab[..., 1], lab[..., 2]) - 14) / 14, 0, 1)
    seam = np.clip(.95 - up(ao, N), 0, .5)
    n = f(.045, 80) + .45 * f(.016, 81) + .55 * f(.22, 82) + .8 * seam
    chip = sm(.62, .74, n); edge = sm(.52, .62, n) * (1 - chip)       # bare dark steel, with a pale rim of primer
    grime = np.clip(.5 * f(.3, 83) + .3 * f(.09, 84) + 1.1 * seam, 0, 1)
    scr = scratches(p, 60).reshape(N, N)
    col = col * (1 - .38 * (grime * paint)[..., None]) * (1 + .16 * (scr * paint)[..., None])
    w = (edge * paint * .45)[..., None]; col = col * (1 - w) + np.array([205, 168, 120]) * w
    w = (chip * paint * .92)[..., None]; col = col * (1 - w) + (np.array([58, 48, 44]) * (1 + .25 * f(.012, 85)[..., None])) * w
    ed = ndi.distance_transform_edt(~hit, return_distances=False, return_indices=True)
    col = np.clip(col[ed[0], ed[1]], 0, 255)
    print("   chips on %.1f %% of the paint" % (100 * (chip * paint)[hit].sum() / paint[hit].sum()))
    return col


def scratches(p, seed):
    """long thin lines in a few directions, in patches"""
    out = np.zeros(len(p), np.float32)
    for i, a in enumerate((.3, 1.4, 2.5)):
        d = np.array([np.cos(a), np.sin(a), .4]); d /= np.linalg.norm(d)
        along = p @ d
        q = np.stack([p[:, 0] / .02, p[:, 1] / .02, p[:, 2] / .02], -1) - np.outer(along / .02, d) * .97
        out = np.maximum(out, np.exp(-(noise(q, seed + i) / .035) ** 2) * sm(.25, .55, noise(p / .09, seed + 10 + i)))
    return out


def bake(d, k):
    size = N
    A = np.zeros((size, size, 10), np.float32); hit = np.zeros((size, size), bool); ao = np.ones((512, 512), np.float32); h5 = np.zeros((512, 512), bool)
    for i in range(KINDS[k]):
        g = lambda part, t, c: np.fromfile(os.path.join(d, "%s%d_%s.bin" % (k, i, part)), t).reshape(-1, c)
        v, n, t, uv, tri = g("v", "<f4", 3), g("n", "<f4", 3), g("t", "<f4", 4), g("uv", "<f4", 2), g("i", "<i4", 3)
        v = v / SCALE.get(k, 1)
        a, h = raster(uv, tri, np.hstack([v, n, t]), size)
        A[h] = a[h]; hit |= h
        b, h = raster(uv, tri, np.hstack([v, n]), 512)
        ao[h] = shade(v, tri, b[..., :3], b[..., 3:], h, 24, .12)[h]; h5 |= h
    A = spread(A, hit)
    pos, nor = A[..., :3], unit(A[..., 3:6])
    tan = unit(A[..., 6:9] - nor * (A[..., 6:9] * nor).sum(-1, keepdims=True))
    bit = np.cross(nor, tan) * np.sign(A[..., 9:10])
    pic, mr, old = pictures(k)
    if k == "crane_base":
        col = chips(pic, pos.reshape(-1, 3), spread(ao, h5), hit); save(col, os.path.join(ROOT, "godot", "models", "citizens", "looks", "g645_%s_color.webp") % k)
        pic = col.reshape(M, 2, M, 2, 3).mean((1, 3)).astype(np.float32)
    lab = C.to_lab(pic.astype(float)); mr = mr / 255; old = old / 127.5 - 1
    rough, metal = mr[..., 1], mr[..., 2]
    chroma, L = np.hypot(lab[..., 1], lab[..., 2]), lab[..., 0]
    lamp = ndi.gaussian_filter((rough < .16).astype(np.float32), 1)                    # eyes, lamps and glass
    bare = np.clip((metal - .5) / .2, 0, 1) * (1 - lamp)
    paint = np.clip((chroma - 14) / 14, 0, 1) * (1 - bare) * (1 - lamp)
    white = np.clip((L - 78) / 8, 0, 1) * np.clip(1 - metal * 3, 0, 1) * (1 - lamp)      # the painted cogs
    paint = np.maximum(paint, white)
    dark = np.clip(1 - bare - paint - lamp, 0, 1)
    print("%s: paint %.0f %%, dark plate %.0f %%, bare metal %.0f %%, lamps %.1f %%" % (k, *(100 * m.mean() for m in (paint, dark, bare, lamp))))

    # the step where paint ends: a height in texture space, turned into a slope on the body
    h = ndi.gaussian_filter(up(np.maximum(paint, dark * .6), N), 1.6) * CHIP
    hv, hu = np.gradient(h); Pv, Pu = np.gradient(pos, axis=(0, 1))
    flat = ndi.uniform_filter(hit.astype(np.float32), 5) > .999
    lu, lv = np.maximum((Pu ** 2).sum(-1), 1e-7), np.maximum((Pv ** 2).sum(-1), 1e-7)
    G = Pu * (hu / lu)[..., None] + Pv * (hv / lv)[..., None]
    step = np.where(flat, 1, 0)
    gx = np.clip((G * tan).sum(-1), -.45, .45) * step; gy = np.clip((G * bit).sum(-1), -.45, .45) * step

    P, T, B = (a.reshape(-1, 3) for a in (pos, tan, bit))
    wp, wd, wb = (up(m, N).ravel() for m in (paint, dark, bare))
    coarse, scr = np.zeros(N * N, np.float32), np.zeros(N * N, np.float32)
    def height(p, i):
        s = scratches(p, 60)
        dent = -.003 * sm(.35, .75, noise(p / .1, 50))
        return (dent + wp[i] * (.00012 * noise(p / .007, 51) - 0.00034 * s) + wd[i] * (.00022 * noise(p / .0055, 52) - .0003 * s)
                + wb[i] * .00009 * noise(p / [.05, .004, .05], 53)), s
    eps = .0004; idx = np.nonzero(hit.ravel())[0]; on = 1 - np.clip(up(lamp, N).ravel(), 0, 1)
    for part in np.array_split(idx, len(idx) // 500000 + 1):
        p = P[part]; h0, s = height(p, part); scr[part] = s
        gx.reshape(-1)[part] += (height(p + T[part] * eps, part)[0] - h0) / eps
        gy.reshape(-1)[part] += (height(p + B[part] * eps, part)[0] - h0) / eps
        coarse[part] = noise(p / .16, 54) + .5 * noise(p / .05, 55)
    gx *= on.reshape(N, N); gy *= on.reshape(N, N)
    nx, ny = up(old[..., 0], N) - gx, up(old[..., 1], N) - gy
    s = np.maximum(1, np.hypot(nx, ny) / .95); nx /= s; ny /= s
    off = ndi.distance_transform_edt(~hit) > 24; nx[off] = 0; ny[off] = 0
    # patch borders run on
    ed = ndi.distance_transform_edt(~hit, return_distances=False, return_indices=True)
    keep = ~off; nx = np.where(keep, nx[ed[0], ed[1]], 0); ny = np.where(keep, ny[ed[0], ed[1]], 0)
    out = os.path.join(ROOT, "godot", "models", "citizens", "looks", "g645_%s_%s.webp")
    img = np.stack([nx * 127.5 + 127.5, ny * 127.5 + 127.5, np.full_like(nx, 255)], -1)
    q = SMALL.get(k, 1)
    save(img.reshape(N // q, q, N // q, q, 3).mean((1, 3)) if q > 1 else img, out % (k, "normal"))

    ao = spread(ao, h5)
    small = lambda a: a.reshape(N, N)[ed[0], ed[1]].reshape(M, 2, M, 2).mean((1, 3))
    grime, scuff = small(coarse), small(scr)
    ao1 = up(ao, M)
    r = np.zeros((M, M), np.float32)
    for m, ro in ((paint, .37), (dark, .5), (bare, .33)):
        r += m * (ro + (rough - (rough * m).sum() / max(m.sum(), 1)) * .8)
    r += (1 - lamp) * (.15 * np.clip(grime, -1, 1) + .24 * scuff + .22 * np.clip(.85 - ao1, 0, 1)) * (1 - .5 * bare)
    r = r * (1 - lamp) + np.minimum(rough, .12) * lamp
    print("   roughness %.2f -> %.2f; shade mean %.2f" % (rough[small(hit * 1.) > .9].mean(), r[small(hit * 1.) > .9].mean(), ao[h5].mean()))
    save(np.stack([ao1, np.clip(r, .06, 1), metal], -1) * 255, out % (k, "orm"))


def steel():
    """hammered, scuffed plate: tone, normals and roughness, all wrapping round at the edges"""
    n = 512; rng = np.random.default_rng(645)
    fy, fx = np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n, indexing="ij")
    def field(sx, sy):       # smooth noise with about sx by sy features across the tile
        a = np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * np.exp(-(fx / sx) ** 2 - (fy / sy) ** 2)).real
        return (a - a.mean()) / a.std()
    big, mid, fine = field(3, 3), field(9, 9), field(60, 60)
    lines = np.zeros((n, n))
    for sx, sy in ((3, 110), (110, 4), (90, 7)):
        lines = np.maximum(lines, np.exp(-(field(sx, sy) / .05) ** 2) * np.clip(field(4, 4) - .5, 0, 1))
    dents = -np.clip(field(6, 6) - 1.5, 0, 1.2)
    h = dents * 3.2 + mid * .25 + fine * .05 - lines * .5
    gy, gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2, (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    tone = .88 + .022 * big + .010 * mid + .012 * fine + .10 * lines - .10 * np.clip(field(5, 5) - 1, 0, 1)
    warm = np.clip(field(4, 4) - .9, 0, 1) * .12          # a breath of old rust in places
    rgb = np.stack([tone + warm * .3, tone - warm * .4, tone - warm], -1)
    rough = .46 + .09 * big + .05 * fine + .22 * lines + .3 * warm
    out = os.path.join(ROOT, "godot", "models", "citizens", "looks", "g645_steel_%s.webp")
    save(rgb * 255, out % "color"); save(np.stack([.5 - gx, .5 + gy, np.ones_like(gx)], -1) * 255, out % "normal"); save(rough * 255, out % "rough")
    print("steel: mean tone %.3f, mean roughness %.3f" % (np.clip(rgb, 0, 1).mean(), rough.mean()))


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[2] == "steel": steel()
    if len(sys.argv) > 2 and sys.argv[2] == "steel": sys.exit()
    for s in ([sys.argv[2]] if len(sys.argv) > 2 else list(KINDS)):
        bake(sys.argv[1], s)
