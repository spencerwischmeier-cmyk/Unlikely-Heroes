"""metal507: one tileable worn-paint set (albedo to tint, roughness, normal) for enemy hardware without textures.
Run: python3 art/metal507_textures.py  ->  godot/textures/worn_{albedo,rough,normal}.png"""
import os
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(507)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "textures")


def noise(cells, cy=None):
    """Tileable value noise 0..1 with `cells` cells across (and `cy` down)."""
    cy = cy or cells
    g = rng.random((cy, cells))
    y = np.arange(N) * cy / N
    x = np.arange(N) * cells / N
    y0, x0 = y.astype(int), x.astype(int)
    fy, fx = y - y0, x - x0
    fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None, :]
    a, b = g[y0][:, x0], g[y0][:, (x0 + 1) % cells]
    c, d = g[(y0 + 1) % cy][:, x0], g[(y0 + 1) % cy][:, (x0 + 1) % cells]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def step(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


broad = noise(4) * 0.6 + noise(9) * 0.4
fine = noise(24) * 0.45 + noise(53) * 0.33 + noise(120) * 0.22
chip = step(0.665, 0.69, fine * 0.72 + broad * 0.42 - 0.02)            # chipped to dark primer, in clusters
rim = step(0.64, 0.665, fine * 0.72 + broad * 0.42 - 0.02) - chip      # the pale lip around a chip
drip = step(0.62, 0.9, noise(70, 3) * 0.6 + noise(23, 2) * 0.4) * step(0.35, 0.7, noise(5))
grime = step(0.45, 0.85, noise(6) * 0.6 + noise(15) * 0.4)

scratch = np.zeros((N, N))
for _ in range(70):
    x, y, a, ln = rng.random() * N, rng.random() * N, rng.normal(0.5, 0.5), rng.integers(12, 60)
    for t in range(ln):
        scratch[int(y + np.sin(a) * t) % N, int(x + np.cos(a) * t) % N] = 1 - abs(t / ln - 0.5)

alb = 0.97 - 0.13 * grime - 0.12 * drip - 0.05 * (fine - 0.5)
alb = alb * (1 - 0.68 * chip) + 0.05 * rim + 0.08 * scratch * (1 - chip)
rough = 0.42 + 0.16 * grime + 0.10 * drip + 0.12 * chip - 0.10 * scratch
h = -1.0 * chip + 0.15 * fine - 0.35 * scratch
dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.9
dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.9
nz = 1 / np.sqrt(dx * dx + dy * dy + 1)
nrm = np.stack([-dx * nz, dy * nz, nz], -1) * 0.5 + 0.5


def save(name, a):
    a = np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(a if a.ndim == 3 else np.repeat(a[..., None], 3, -1)).save(os.path.join(OUT, name + ".png"))


save("worn_albedo", alb)
save("worn_rough", rough)
save("worn_normal", nrm)
print("chips %.1f%%, mean albedo %.2f, mean rough %.2f" % (chip.mean() * 100, alb.mean(), rough.mean()))
