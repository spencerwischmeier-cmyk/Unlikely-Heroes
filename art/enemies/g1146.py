"""g1146: the pictures for the enemies' second close-up pass (PC), in godot/models/citizens/looks/ (web/build.sh leaves that folder out):
  g1146_crew_roller_color/normal/orm.webp  the Work Crew's and the Crew Chief's pictures with the two wheel hubs painted anew: a round
                         disc with a steel ring, bolts and a cog, worn like the rest, instead of a smeared patch with a stretched
                         white card. Laid on by where each point sits on the wheel, so nothing stretches; the rest comes out as in g645
  g1146_chief.webp       the word on the Crew Chief's helmet: worn cream stencil letters on clear
No new shapes, nothing bought. From the repo root:

    godot --headless --path godot -s res://scripts/level/g645/g645_dump.gd -- /tmp/g645
    python3 art/enemies/g1146.py /tmp/g645
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

import g645
from g645 import KINDS, N, M, ROOT, ndi, noise, raster, save, sm, spread, up

LOOKS = os.path.join(ROOT, "godot", "models", "citizens", "looks")
K = "crew_roller"
MID = .08                    # the hubs' middle, forward of the wheel's own (they sit at +x and -x, half way up)
ORANGE, CREAM, STEEL, DARK = (np.array(c, np.float32) for c in ((203, 147, 34), (226, 214, 186), (142, 144, 148), (58, 67, 76)))


def hub(p):
    """for points on the wheel: how much each paint covers, and how much of the old picture goes"""
    y, z = p[..., 1], p[..., 2] - MID
    r, a = np.hypot(y, z), np.arctan2(y, z)
    soft = lambda d, w=.0011: np.clip(.5 - d / (2 * w), 0, 1)              # inside (d below 0) or out, over about a texel
    # the panel is a lens .200 long and .175 high with a pressed groove round it: only what lies inside the groove is painted anew
    lens = np.maximum(np.hypot(y - .035, z), np.hypot(y + .035, z)) - .211
    new = soft(lens + .004, .003) * (np.abs(p[..., 0]) > .3)
    disc = soft(r - .136)
    ring = soft(np.abs(r - .145) - .0085)
    bolt = np.minimum(a % (np.pi / 3), np.pi / 3 - a % (np.pi / 3))
    bolts = soft(np.hypot(r * np.cos(bolt) - .108, r * np.sin(bolt)) - .0095)
    teeth = .058 + .013 * np.clip(np.cos(a * 8) * 3, -1, 1)
    cog = soft(r - teeth) * (1 - soft(r - .027))
    return new, disc, ring, bolts, cog


def paint(pos, old):
    n, m = (noise(pos.reshape(-1, 3) / c, s).reshape(pos.shape[:2]) for c, s in ((.030, 91), (.011, 92)))
    new, disc, ring, bolts, cog = hub(pos)
    wear = sm(.50, .62, n + .5 * m)                                            # chipped to the steel here and there
    grime = np.clip(.5 + .6 * noise(pos.reshape(-1, 3) / .09, 93).reshape(n.shape) + .25 * m, 0, 1)
    col = np.broadcast_to(DARK, old.shape).copy()
    def lay(c, w):
        nonlocal col
        col = col * (1 - w[..., None]) + c * w[..., None]
    lay(ORANGE, disc * (1 - wear))
    lay(DARK, disc * np.clip(1 - np.abs(np.hypot(pos[..., 1], pos[..., 2] - MID) - .080) / .0022, 0, 1) * .75)      # a pressed line
    lay(CREAM, cog * (1 - np.clip(wear + sm(.33, .45, m - .4 * n), 0, 1)))
    r = np.hypot(pos[..., 1], pos[..., 2] - MID)
    lay(DARK * .45, np.clip(1 - np.abs(r - .1555) / .004, 0, 1) * .8)          # shade round the outside of the ring
    lay(STEEL * (1 + .16 * n + .12 * m)[..., None], np.maximum(ring, bolts))
    col = col * (1 - .30 * grime * disc - .12 * grime * ring)[..., None]
    return old * (1 - new[..., None]) + col * new[..., None], new, disc * (1 - wear), np.maximum(ring, bolts), cog


def crew(dump):
    A = np.zeros((N, N, 3), np.float32); hit = np.zeros((N, N), bool)
    g = lambda part, t, c, i=0: np.fromfile(os.path.join(dump, "%s%d_%s.bin" % (K, i, part)), t).reshape(-1, c)
    a, hit = raster(g("uv", "<f4", 2), g("i", "<i4", 3), g("v", "<f4", 3), N)
    head = raster(g("uv", "<f4", 2, 1), g("i", "<i4", 3, 1), g("v", "<f4", 3, 1), N)[1]
    A[hit] = a[hit]; pos = spread(A, hit)
    pic, mr, nor = _pictures(K)
    # the head's part of the picture stays as it is, also the few scraps of it that lie over the hubs
    near = (ndi.distance_transform_edt(~hit) < 24) & ~ndi.binary_dilation(head, iterations=3)
    big, new, orange, steel, cog = paint(pos, np.stack([up(pic[..., i], N) for i in range(3)], -1))
    new = new * near
    big = np.stack([up(pic[..., i], N) for i in range(3)], -1) * (1 - near[..., None]) + big * near[..., None]
    save(np.clip(big, 0, 255), os.path.join(LOOKS, "g1146_%s_color.webp" % K))
    half = lambda x: x.reshape(M, 2, M, 2, -1).mean((1, 3)).squeeze()
    w, o, s, c = (half(x) for x in (new, orange, steel, cog))
    rough, metal = np.full((M, M), .52), np.full((M, M), .35)                     # dark plate, then paint, then bare steel
    for m, ro, me in ((np.maximum(o, c), .4, .05), (s, .34, .95)):
        rough, metal = rough * (1 - m) + ro * m, metal * (1 - m) + me * m
    mr = mr.copy()
    mr[..., 1] = mr[..., 1] * (1 - w) + rough * 255 * w; mr[..., 2] = mr[..., 2] * (1 - w) + metal * 255 * w
    nor = nor * (1 - w[..., None]) + np.array([127.5, 127.5, 255.]) * w[..., None]
    g645.pictures = lambda k: [half(big).astype(np.float32), mr.astype(np.float32), nor.astype(np.float32)]
    g645.save = lambda img, path: save(img, path.replace("g645_", "g1146_"))
    g645.bake(dump, K)


def chief():
    w, h, q = 640, 224, 4
    big = Image.new("L", (w * q, h * q)); d = ImageDraw.Draw(big)
    f = ImageFont.truetype(os.path.join(ROOT, "godot", "fonts", "BlackOpsOne-Regular.ttf"), 185 * q)
    b = d.textbbox((0, 0), "CHIEF", font=f)
    d.text(((w * q - b[0] - b[2]) / 2, (h * q - b[1] - b[3]) / 2), "CHIEF", font=f, fill=255)
    a = np.asarray(big.resize((w, h), Image.LANCZOS), np.float32) / 255
    y, x = np.mgrid[:h, :w].astype(np.float32); p = np.stack([x, y, np.zeros_like(x)], -1).reshape(-1, 3)
    n, m = (noise(p / c, s).reshape(h, w) for c, s in ((34, 95), (9, 96)))
    a = a * (1 - .92 * sm(.42, .56, n + .55 * m))
    tone = 1 - .10 * np.clip(.5 + n, 0, 1) - .05 * np.clip(m, 0, 1)
    img = np.dstack([CREAM * tone[..., None], a * 255]).clip(0, 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(LOOKS, "g1146_chief.webp"), quality=92, method=6, exact=True)
    print("chief: text covers %.0f %% of %d x %d" % (100 * a.mean(), w, h), (b[2] - b[0]) / q)


_pictures = g645.pictures
if __name__ == "__main__":
    chief(); crew(sys.argv[1])
