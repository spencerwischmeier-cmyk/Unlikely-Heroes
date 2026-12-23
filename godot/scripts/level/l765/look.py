#!/usr/bin/env python3
"""Scores --l765-look / l765_bench pictures: how far Dodger stands off what is behind him.
  look.py <dir> [sheet.jpg]
Per shot, from the picture with and without him: size (share of the picture), edge = colour difference (Lab dE) between a thin band inside
his outline and the same band just outside it, light = the same in lightness only, lost = share of the outline with dE under 10.
'new' is g649's shell, 'old' the shell before; jets = lightness his flames add where they are drawn."""
import sys, os, glob, cv2, numpy as np
d = sys.argv[1]; rows = []; tiles = []
lab = lambda p: cv2.cvtColor(cv2.imread(p).astype(np.float32) / 255, cv2.COLOR_BGR2Lab)
def edge(a, m):
    # each outline point against the mean colour a few px outside it, so a two-tone background counts where it is
    k = np.ones((3, 3), np.uint8); inn = m & ~cv2.erode(m, k, iterations=3); out = cv2.dilate(m, k, iterations=5) & ~cv2.dilate(m, k, iterations=1)
    w = cv2.blur(out.astype(np.float32), (13, 13)); bg = cv2.blur(a * out[..., None].astype(np.float32), (13, 13)) / np.maximum(w, 1e-4)[..., None]
    ok = (inn > 0) & (w > 0.02); de = np.linalg.norm(a - bg, axis=2)[ok]
    return de.mean(), np.abs(a - bg)[..., 0][ok].mean(), (de < 10).mean()
for f in sorted(glob.glob(d + "/*_old.png")):
    p = f[:-8]; a, none, nojet, old = (lab(p + s) for s in ("_a.png", "_none.png", "_nojet.png", "_old.png"))
    diff = (np.linalg.norm(nojet - none, axis=2) > 4).astype(np.uint8)
    n, lb, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(diff, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)))
    if n < 2: continue
    i = 1 + st[1:, 4].argmax()
    if st[i, 4] < 150: continue
    m = (lb == i).astype(np.uint8)
    j = (a - nojet)[..., 0]; jm = j > 3
    rows.append([os.path.basename(p), m.mean() * 100, *edge(nojet, m), *edge(old, m), jm.mean() * 100, j[jm].mean() if jm.any() else 0])
    x, y, w, h = st[i, :4]; c = (x + w // 2, y + h // 2); r = int(max(w, h) * 0.9) + 12
    def crop(s):
        im = cv2.copyMakeBorder(cv2.imread(p + s), r, r, r, r, cv2.BORDER_CONSTANT); return cv2.resize(im[c[1]:c[1] + 2 * r, c[0]:c[0] + 2 * r], (300, 300), interpolation=cv2.INTER_AREA)
    t = np.hstack([crop("_old.png"), crop("_a.png")]); cv2.putText(t, "%s old | new" % rows[-1][0], (6, 18), 0, 0.5, (255, 255, 255), 1); tiles.append(t)
print("shot  size%  new: edge light lost | old: edge light lost | jets% light")
for r in rows: print("%s  %5.2f  %5.1f %5.1f %4.2f | %5.1f %5.1f %4.2f | %5.2f %4.1f" % tuple(r))
if rows: print("mean  %5.2f  %5.1f %5.1f %4.2f | %5.1f %5.1f %4.2f | %5.2f %4.1f" % tuple(np.mean([r[1:] for r in rows], axis=0)))
if len(sys.argv) > 2 and tiles:
    while len(tiles) % 3: tiles.append(np.zeros_like(tiles[0]))
    cv2.imwrite(sys.argv[2], np.vstack([np.hstack(tiles[k:k + 3]) for k in range(0, len(tiles), 3)]))
