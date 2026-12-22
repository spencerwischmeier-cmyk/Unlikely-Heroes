"""spark516: the burst where a shot lands on a bot.
Run: python3 art/spark516_textures.py  ->  godot/textures/fx/spark516_0.png to _3.png (added to the picture: white-hot
core, spikes that cool to orange, a few flecks)"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "textures", "fx")
rng = np.random.default_rng(516)
N = 256
y, x = (np.mgrid[0:N, 0:N] + 0.5) / N * 2 - 1
r, a = np.hypot(x, y), np.arctan2(y, x)


def burst():
    v = np.clip((0.42 - r) / 0.28, 0, 1) ** 1.4 * 1.3                     # core
    n = 11
    for k in range(n):
        t = 2 * np.pi * (k + rng.uniform(-0.35, 0.35)) / n
        long = rng.choice([rng.uniform(0.55, 0.72), rng.uniform(0.80, 0.95)], p=[0.6, 0.4])
        d = (a - t + np.pi) % (2 * np.pi) - np.pi
        along, off = r * np.cos(d), np.abs(r * np.sin(d))
        w = 0.085 * np.clip(1 - along / long, 0, 1) ** 0.8 + 0.002        # a needle: wide at the core, a point at the end
        v = np.maximum(v, np.clip((w - off) / 0.018 + 0.5, 0, 1) * (along > 0) * np.clip((long - along) / (long * 0.7), 0, 1))
    for _ in range(9):
        t, d, s = rng.random() * 2 * np.pi, rng.uniform(0.45, 0.85), rng.uniform(0.012, 0.024)
        v = np.maximum(v, np.clip((s - np.hypot(x - np.cos(t) * d, y - np.sin(t) * d)) / 0.012 + 0.5, 0, 1) * 0.7)
    v = np.maximum(v, np.clip(1 - r / 0.8, 0, 1) ** 1.8 * 0.45)          # a little light round it
    return np.clip(v, 0, 1) * np.clip((0.97 - r) / 0.06, 0, 1)


for i in range(4):
    v = burst()
    c = np.dstack([np.ones_like(v), 0.52 + 0.48 * v ** 0.8, 0.18 + 0.82 * v ** 1.6, v])
    Image.fromarray((c * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "spark516_%d.png" % i))
    print(i, "mean", round(float(v.mean()), 3))
