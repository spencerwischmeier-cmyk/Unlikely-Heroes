"""mark512: what a blast leaves on the floor.
Run: python3 art/mark512_textures.py  ->  godot/textures/fx/mark512_soot.png (2 x 2 sheet of burn marks, white, shape in
alpha) and mark512_ring.png (shock ring: crisp front, streaky dust behind it; white, shape in alpha)"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "textures", "fx")
rng = np.random.default_rng(512)


def grid(n):
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    return np.hypot(x, y), (np.arctan2(y, x) / (2 * np.pi)) % 1.0


def noise(u, v, cu, cv):
    """Value noise, wrapping in u (so it can run round a circle)."""
    g = rng.random((cv + 2, cu))
    p, q = u * cu, np.clip(v, 0, 1) * cv
    i, j = p.astype(int), q.astype(int)
    f, h = p - i, q - j
    f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
    a, b = i % cu, (i + 1) % cu
    return (g[j, a] * (1 - f) + g[j, b] * f) * (1 - h) + (g[j + 1, a] * (1 - f) + g[j + 1, b] * f) * h


def soot(n=256):
    r, a = grid(n)
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n
    reach = 0.50 + 0.20 * noise(a, r * 0, 7, 1) + 0.22 * noise(a, r * 0, 23, 1) ** 2      # soot thrown out in tongues
    body = np.clip((reach - r) / 0.26, 0, 1)
    rays = noise(a, r * 0.25, 90, 3) * 0.65 + noise(a, r * 0.3, 190, 4) * 0.35            # streaks that run outwards
    thin = np.clip((r - 0.16) / 0.4, 0, 1)
    al = body * (1 - 0.75 * thin * (1 - np.clip((rays - 0.25) / 0.45, 0, 1)))
    al = np.maximum(al, np.clip((0.88 - r) / 0.5, 0, 1) * np.clip((rays - 0.66) / 0.2, 0, 1) * 0.55)
    blot = noise(x, y, 9, 9) * 0.6 + noise(x, y, 27, 27) * 0.4
    al *= 0.72 + 0.5 * blot
    al *= 1 - 0.38 * np.clip((0.15 - r) / 0.12, 0, 1)                                     # blown clean in the middle
    for _ in range(26):                                                                    # flecks round it
        t, d, s = rng.random() * 2 * np.pi, rng.uniform(0.55, 0.86), rng.uniform(0.008, 0.022)
        q = np.hypot(x * 2 - 1 - np.cos(t) * d, y * 2 - 1 - np.sin(t) * d)
        al = np.maximum(al, np.clip((s - q) / 0.01 + 0.5, 0, 1) * 0.8)
    return np.clip(al, 0, 1) * np.clip((0.96 - r) / 0.08, 0, 1)


def ring(n=512):
    r, a = grid(n)
    wob = 0.90 + 0.012 * (noise(a, r * 0, 11, 1) - 0.5)
    front = np.clip((wob - r) / 0.02, 0, 1)
    d = np.clip((wob - r) / 0.34, 0, 1)                                                    # 0 at the front, 1 at the tail
    streak = noise(a, r * 0.4, 120, 3) * 0.6 + noise(a, r * 0.6, 260, 5) * 0.4
    tail = (1 - d) ** 1.5 * (0.5 + 0.9 * streak)
    lip = np.exp(-((wob - 0.035 - r) / 0.03) ** 2)
    return np.clip(front * np.maximum(tail * 0.9, lip), 0, 1)


def save(al, name):
    al = (al * 255 + 0.5).astype(np.uint8)
    w = np.full_like(al, 255)
    Image.fromarray(np.dstack([w, w, w, al]), "RGBA").save(os.path.join(OUT, name))
    print(name, "mean alpha", round(float(al.mean()) / 255, 3))


c = [soot() for _ in range(4)]
save(np.vstack([np.hstack(c[:2]), np.hstack(c[2:])]), "mark512_soot.png")
save(ring(), "mark512_ring.png")
