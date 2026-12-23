"""g871: plaster and cut stone for the Dock Plaza's houses, and a finer close-up layer for painted things. No credits, no Blender.
The house walls wore the painted sheet-metal picture (panel seams, rivets, scratches) and the stone feet and pilasters the deck
plates. All pictures tile. The average colour is that of the picture each one replaces, so a wall keeps its colour.
Run: python3 art/g871_textures.py  ->  godot/textures/g871/
  plaster_{albedo,normal}     1024 px over 2 m: trowel sweeps, sand grain, hairline cracks, a few small chips
  limestone_{albedo,normal}   1024 px over 2 m: courses of 50 cm, blocks of 1 m in running bond, worn edges, pits
  grime_{albedo,normal}       1024 px in place of wall90's 256: the same faint blotches, with grain of 2 mm instead of 1 cm lumps
"""
import os
import numpy as np
from PIL import Image

TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "textures")
OUT = os.path.join(TEX, "g871")
N = 1024
rng = np.random.default_rng(871)


def noise(size, ax=1.0, ay=1.0):
    """Periodic noise, about -1..1 (3 sigma); features `size` px across, stretched by 1/ax and 1/ay."""
    fy = np.fft.fftfreq(N)[:, None] * ay
    fx = np.fft.fftfreq(N)[None, :] * ax
    g = np.exp(-(fx * fx + fy * fy) * size * size * 4)
    r = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * g))
    return (r - r.mean()) / (r.std() * 3)


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(v, size):
    f = np.fft.fftfreq(N)
    g = np.exp(-(f[None, :] ** 2 + f[:, None] ** 2) * size * size * 4)
    return np.real(np.fft.ifft2(np.fft.fft2(v) * g))


def lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def mean_of(name):
    a = np.asarray(Image.open(os.path.join(TEX, name)).convert("RGB")).astype(np.float64) / 255
    return lin(a).mean((0, 1))


def save(name, a):
    Image.fromarray(np.round(np.clip(a, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def albedo(name, shade, tint, mean):
    """`shade` is linear, about 1; `tint` how far each channel follows a warm or cool shift. The average becomes `mean`."""
    a = shade[..., None] * tint
    save(name, srgb(a * (mean / a.mean((0, 1)))))


def normal(name, h, depth):
    """h in px of height; y up as Godot wants it"""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2 * depth
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2 * depth
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    save(name, n * 0.5 + 0.5)


def warm(v, k=0.05):
    return np.stack([1 + v * k, 1 + v * k * 0.15, 1 - v * k], -1)


os.makedirs(OUT, exist_ok=True)
mid, fine, grit = noise(30), noise(7), noise(2.2)

# plaster: sweeps of a trowel lie crosswise in patches; a crack is where a slow field crosses zero, and only here and there
sweep = np.where(noise(120) > 0, noise(10, 0.12, 1.0), noise(10, 1.0, 0.2))
sweep = blur(sweep, 5)
wide = noise(150)
line = np.abs(noise(70) + noise(16) * 0.16 + noise(5) * 0.03)
crack = (1 - step(0.0015, 0.007, line)) * step(0.22, 0.42, noise(110))
chip = step(0.86, 0.90, noise(16) + noise(5) * 0.12)
h = sweep * 1.6 + mid * 1.2 + fine * 0.35 + grit * 0.55 - crack * 1.6 - blur(chip, 2) * 2.2
normal("plaster_normal", h, 0.55)
shade = 1 + wide * 0.10 + mid * 0.06 + sweep * 0.05 + grit * 0.05 - crack * 0.34 - chip * 0.20
albedo("plaster_albedo", shade, warm(wide + mid * 0.5), mean_of("paint_albedo.png"))

# limestone: distance to the nearest joint, a little wobbly; every block its own shade and tilt
yy, xx = np.mgrid[0:N, 0:N].astype(np.float64)
wob = noise(26) * 2.2 + noise(8) * 1.2
row = np.floor(((yy + wob) % N) / 256).astype(int) % 4
ex = (xx + noise(26) * 2.2 + noise(8) * 1.2 + np.where(row % 2 == 1, 256, 0)) % N
col = np.floor(ex / 512).astype(int) % 2
ly = ((yy + wob) % N) % 256
lx = ex % 512
d = np.minimum(np.minimum(ly, 256 - ly), np.minimum(lx, 512 - lx))
joint = 1 - step(2.0, 4.5, d)
worn = 1 - step(3.0, 15.0, d + noise(12) * 5)
own = rng.uniform(-1, 1, (4, 2))[row, col]
pit = step(0.56, 0.68, noise(6) + noise(40) * 0.25)
tool = noise(3.5, 0.10, 1.0)
h = -joint * 5.0 - worn * 3.0 + mid * 1.4 + fine * 0.5 + grit * 0.55 + tool * 0.7 - blur(pit, 2) * 2.4
normal("limestone_normal", h, 0.55)
shade = 1 + own * 0.09 + wide * 0.07 + mid * 0.08 + grit * 0.07 + tool * 0.03 + worn * 0.05 - joint * 0.42 - pit * 0.22
albedo("limestone_albedo", shade, warm(own * 0.8 + mid * 0.6), mean_of("deck_albedo.png"))

# wall90's layer: 0.9 with faint blotches, times the surface below it
blot, spk = noise(150) * 0.6 + noise(60) * 0.4, noise(4)
v = 0.9 + blot * 0.085 + noise(20) * 0.025 + grit * 0.02 - np.maximum(0, spk - 0.62) * 0.35
save("grime_albedo", v[..., None] * np.array([1, 0.985, 0.96]))
normal("grime_normal", noise(3.2) * 0.55 + noise(12) * 0.5, 0.35)
