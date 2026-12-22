"""puff510: a 2 x 2 sheet of shaded smoke billows for fight smoke, dust and fire.
Run: python3 art/puff510_textures.py  ->  godot/textures/fx/puff510.png (white, shaded, soft edge in alpha)"""
import os
import numpy as np
from PIL import Image

N = 256
rng = np.random.default_rng(510)
yy, xx = (np.mgrid[0:N, 0:N] + 0.5) / N * 2 - 1


def noise(cells):
    g = rng.random((cells + 1, cells + 1))
    p = np.arange(N) * cells / N
    i = p.astype(int)
    f = p - i
    f = f * f * (3 - 2 * f)
    fy, fx = f[:, None], f[None, :]
    return (g[i][:, i] * (1 - fx) + g[i][:, i + 1] * fx) * (1 - fy) + (g[i + 1][:, i] * (1 - fx) + g[i + 1][:, i + 1] * fx) * fy


def puff():
    warp = 0.13
    x = xx + (noise(5) - 0.5) * warp * 2 + (noise(13) - 0.5) * warp
    y = yy + (noise(5) - 0.5) * warp * 2 + (noise(13) - 0.5) * warp
    lobes = [(0.0, 0.05, 0.46)]
    for k in range(9):                                   # a ring of smaller billows round a big one
        a = 2 * np.pi * (k + rng.random() * 0.7) / 9
        d = rng.uniform(0.26, 0.5)
        lobes.append((np.cos(a) * d, np.sin(a) * d * 0.9, rng.uniform(0.17, 0.34)))
    h = np.full((N, N), -1.0)
    shade = 0.62 - 0.18 * y                               # what a thin edge shows
    alpha = np.zeros((N, N))
    for cx, cy, r in lobes:
        dx, dy = (x - cx) / r, (y - cy) / r
        q = dx * dx + dy * dy
        z = np.sqrt(np.clip(1 - q, 0, 1))
        top = z * r + (0.1 if r < 0.4 else 0.0)          # small billows bulge in front of the big one
        lit = np.clip(0.56 + 0.20 * (-dy) - 0.08 * dx + 0.12 * z - 0.20 * y, 0, 1)
        k = 1 / (1 + np.exp(-(top - h) * 11))            # soft hand-over where billows meet, with a crease
        crease = 1 - 0.05 * np.exp(-((top - h) * 11) ** 2) * (h > 0)
        inside = np.clip((1.22 - np.sqrt(q)) / 0.8, 0, 1)
        k = k * inside
        shade = (shade * (1 - k) + lit * k) * np.where(inside > 0.2, crease, 1)
        h = np.where(inside > 0, np.maximum(h, top * inside), h)
        a = inside * inside * (3 - 2 * inside)
        alpha = 1 - (1 - alpha) * (1 - a)
    wisps = noise(22) * 0.6 + noise(44) * 0.4
    alpha = np.clip(alpha - (1 - alpha) * alpha * wisps * 1.6, 0, 1)
    alpha *= np.clip((0.97 - np.hypot(xx, yy)) / 0.2, 0, 1)          # nothing reaches the cell's edge
    shade = shade / (shade * alpha).sum() * alpha.sum() * 0.90       # the old puff's mean brightness
    return np.clip(shade * (0.92 + 0.16 * wisps), 0, 1), alpha


cells = [puff() for _ in range(4)]
s = np.vstack([np.hstack([c[0] for c in cells[:2]]), np.hstack([c[0] for c in cells[2:]])])
a = np.vstack([np.hstack([c[1] for c in cells[:2]]), np.hstack([c[1] for c in cells[2:]])])
im = (np.dstack([s, s, s, a]) * 255 + 0.5).astype(np.uint8)
Image.fromarray(im, "RGBA").save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "textures", "fx", "puff510.png"))
print("mean alpha per cell", [round(float(c[1].mean()), 3) for c in cells])
