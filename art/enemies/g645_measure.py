"""g645: reads g645_shots.gd's --measure picture: brightness (L*) of each bot and of the band along its outline, before and after,
and how much of the outline is the same.   python3 art/enemies/g645_measure.py shots.png"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
W, H = 400, 420
im = np.asarray(Image.open(sys.argv[1]).convert("RGB"), np.float32) / 255
lin = np.where(im > .04045, ((im + .055) / 1.055) ** 2.4, im / 12.92) @ [.2126, .7152, .0722]
L = 116 * np.cbrt(np.maximum(lin, 1e-6)) - 16
for i, name in enumerate(("roller", "plated roller", "work crew", "hornet")):
    r = []
    for q in range(4):
        f = []
        for row in (0, 1):
            x = (i * 8 + q * 2) * W; a, b = (im[row * H:(row + 1) * H, x + k * W:x + k * W + W] for k in (0, 1))
            la, lb = (L[row * H:(row + 1) * H, x + k * W:x + k * W + W] for k in (0, 1))
            m = ndi.binary_fill_holes(ndi.binary_opening(np.abs(a - b).max(-1) > .06)); lab, n = ndi.label(m)
            m = lab == 1 + np.argmax(ndi.sum(m, lab, range(1, n + 1)))
            rim = m & ~ndi.binary_erosion(m, iterations=3)
            f.append((np.median(la[m]), np.median(lb[m] - la[m]), np.median(np.abs(la[rim] - lb[rim])), m))
        r.append([f[0][0], f[1][0], f[0][1], f[1][1], f[0][2], f[1][2], (f[0][3] & f[1][3]).sum() / (f[0][3] | f[1][3]).sum(), f[0][3].sum()])
    r = np.mean(r, 0)
    print("%-14s body L* %.1f -> %.1f | darker than behind by %.1f -> %.1f | outline gap %.1f -> %.1f | same outline %.3f | %d px" % (name, *r))
