#!/usr/bin/env python3
"""gap379 hole finder for --gap379-shots frames.
Magenta (255,0,255) is the void behind everything. The big magenta regions touching the top/side frame
edges are open sky; what is left are enclosed magenta islands (holes, gaps under walls, missing faces)
and thin magenta slivers (seam cracks). Usage: gap379_holes.py <shots dir> [out.json]
Writes holes.json: {cams, holes:[{id, frame, c:[x,y], area, kind, rim:[[x,y]...]}]} and <dir>/marked/*.png."""
import sys, os, json
import numpy as np
from PIL import Image
from scipy import ndimage

d = sys.argv[1]; out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(d, "holes.json")
cams = json.load(open(os.path.join(d, "cams.json")))
os.makedirs(os.path.join(d, "marked"), exist_ok=True)
holes = []
for name in sorted(cams):
    im = np.asarray(Image.open(os.path.join(d, name + ".png")).convert("RGB")).astype(np.int16)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    mag = (r > 235) & (g < 25) & (b > 235)
    lab, n = ndimage.label(mag, structure=np.ones((3, 3)))
    if n == 0: continue
    H, W = mag.shape
    sizes = ndimage.sum(mag, lab, range(1, n + 1))
    objs = ndimage.find_objects(lab)
    mk = None
    for i, sl in enumerate(objs):
        sz = int(sizes[i]); ys, xs = sl
        touches = ys.start == 0 or xs.start == 0 or xs.stop == W   # sky reaches the top or the sides
        if touches and sz > 40: continue                            # open sky (or sky seen past an edge)
        if sz < 2: continue                                         # single-pixel AA speck
        m = lab[sl] == i + 1
        h, w = m.shape
        kind = "crack" if (sz < 0.35 * h * w or min(h, w) <= 2) and max(h, w) >= 4 else "hole"
        cy, cx = ndimage.center_of_mass(m)
        dil = ndimage.binary_dilation(lab == i + 1, iterations=2) & ~mag
        ry, rx = np.nonzero(dil)
        pick = np.linspace(0, len(ry) - 1, min(12, len(ry))).astype(int) if len(ry) else []
        iy, ix = np.nonzero(m)
        ipk = np.linspace(0, len(iy) - 1, min(6, len(iy))).astype(int)
        holes.append({"id": len(holes), "frame": name, "c": [int(xs.start + cx), int(ys.start + cy)],
                      "area": sz, "kind": kind, "bbox": [xs.start, ys.start, xs.stop, ys.stop],
                      "rim": [[int(rx[k]), int(ry[k])] for k in pick],
                      "inner": [[int(xs.start + ix[k]), int(ys.start + iy[k])] for k in ipk]})
        if mk is None: mk = Image.open(os.path.join(d, name + ".png")).convert("RGB")
        from PIL import ImageDraw
        ImageDraw.Draw(mk).rectangle([xs.start - 3, ys.start - 3, xs.stop + 2, ys.stop + 2], outline=(0, 255, 0))
    if mk is not None: mk.save(os.path.join(d, "marked", name + ".png"))
json.dump({"cams": cams, "holes": holes}, open(out, "w"))
by = {}
for h in holes: by.setdefault(h["frame"].rsplit("_", 1)[0], []).append(h)
print("frames %d, holes %d (%d cracks)" % (len(cams), len(holes), sum(h["kind"] == "crack" for h in holes)))
for k in sorted(by, key=lambda k: -sum(h["area"] for h in by[k])):
    print("  %-14s %3d  px %d" % (k, len(by[k]), sum(h["area"] for h in by[k])))
