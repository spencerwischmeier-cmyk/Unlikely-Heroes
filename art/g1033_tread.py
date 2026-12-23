"""g1033: the steel tread plate again (Signal Mast deck, the Sky Berth's ramp). In ground_textures.py's plate the studs met end to
end and read as rows of flowers, and 26 px a stud doesn't divide the picture. Here they are separate lenses, turned by turns, 20 a
plate. The plates, seams, corner bolts, colours and relief are the old ones. Writes godot/textures/g1033/tread_{albedo,normal}.png.
Run: python3 art/g1033_tread.py
"""
import os
import numpy as np
import ground_textures as G
from ground_textures import N, U, V, fbm, sstep, hexc, per_id, grime

CELL = N / 40           # one stud every 7.5 cm (a picture is 3 m wide)
LONG, WIDE = 0.40, 0.115      # half a stud, in cells


def tread():
    k = 2
    fx, fy = (U * k) % 1, (V * k) % 1
    pid = (np.floor(V * k) * k + np.floor(U * k)).astype(int)
    seam = sstep(0.006, 0.014, np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)))
    gx, gy = U * N / CELL, V * N / CELL
    cx, cy = np.floor(gx), np.floor(gy)
    lx, ly = gx - cx - 0.5, gy - cy - 0.5
    flip = ((cx + cy) % 2) == 0
    t = np.where(flip, lx + ly, lx - ly) / np.sqrt(2)      # along the stud
    p = np.where(flip, lx - ly, lx + ly) / np.sqrt(2)      # across it
    lug = sstep(0.0, 0.055, WIDE * (1 - (t / LONG) ** 2) - np.abs(p))
    # none under a corner bolt
    bx = np.minimum(fx, 1 - fx) * N / k; by = np.minimum(fy, 1 - fy) * N / k
    r = np.hypot(bx - 22, by - 22)
    lug = lug * sstep(8, 14, r)
    base = hexc('7f8f9e') * (0.88 + 0.12 * fbm(120)[..., None])
    base = base * (0.95 + 0.1 * per_id(pid, k * k, 71)[..., None])
    worn = sstep(0.2, 0.7, fbm(160))
    col = base * (1.0 + 0.25 * lug[..., None] * (0.5 + worn[..., None]))
    rs = sstep(0.4, 0.8, fbm(40) + 0.6 * (1 - seam)) * 0.6
    col = col * (1 - rs[..., None]) + hexc('8a5530') * rs[..., None]
    bolt = sstep(8, 5, r)
    col = col * (1 - 0.3 * bolt[..., None]) + hexc('c9ccd0') * 0.3 * bolt[..., None]
    col = col * seam[..., None] + hexc('2c3036') * (1 - seam[..., None])
    col *= grime(220, 0.15)[..., None]
    G.save('tread', col, 0.45 - lug * 0.15 * worn + rs * 0.4 + (1 - seam) * 0.3, 0.4 * seam + lug * 0.35 + bolt * 0.3, 7.0)


if __name__ == '__main__':
    G.OUT = os.path.join(G.HERE, '..', 'godot', 'textures', 'g1033'); os.makedirs(G.OUT, exist_ok=True)
    tread()
