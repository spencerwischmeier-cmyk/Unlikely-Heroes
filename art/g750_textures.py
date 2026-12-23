"""g750: worn bare steel, one tileable set for everything made with Mats.metal() (cranes, girders, masts, pylons, spools, railings).
The same wear the shipping containers have (rust585): ragged rust patches with darker and more orange spots inside, stains
running down below them, small pits, and hairline scratches. 1024 px laid over 4 m. No credits, no Blender.
Run: python3 art/g750_textures.py  ->  godot/textures/paint_steel_{dark,light,rm,normal}.png
  dark / light  colour to multiply with the steel's tint; `dark` stores plain steel at 1 / K, so the tint is raised by K
                (g750.gd) and rust can be brighter than the steel round it
  rm            r = roughness, g = metal (rust is neither shiny nor metal)
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "textures")
N = 1024
K = 2.5                                 # same as g750.gd's K
rng = np.random.default_rng(750)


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


def lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def tile(name):
    a = np.asarray(Image.open(os.path.join(OUT, name)).convert("RGB")).astype(np.float64) / 255
    return np.tile(a, (N // a.shape[0], N // a.shape[1], 1))


mid, fine, grit = noise(36), noise(9), noise(3)
field = noise(95) * 0.62 + noise(44) * 0.50 + mid * 0.28 + fine * 0.17 + grit * 0.10
edge = np.quantile(field, 0.915)                                          # a twelfth of the steel has rusted through
rust = step(edge - 0.012, edge + 0.012, field)
halo = step(edge - 0.16, edge, field) * (1 - rust)                        # dull, dirty steel round a patch
pits = step(0.80, 0.88, noise(7)) * step(edge - 0.42, edge - 0.18, field)
rust = np.maximum(rust, pits * 0.85)
deep = step(edge + 0.03, edge + 0.22, field)
# stains: the patch smeared downwards (rows run down the wall), broken into threads
run = np.zeros((N, N))
src = step(edge - 0.01, edge + 0.05, field)
for i in range(1, 150):
    src = np.roll(src, 1, 0)
    run = np.maximum(run, src * (1 - i / 150) ** 1.4)
run *= step(-0.25, 0.55, noise(7, 1.0, 14.0)) * (1 - rust)
grime = step(-0.1, 0.75, noise(110) * 0.6 + noise(40) * 0.4)

scratch = np.zeros((N, N))
for _ in range(150):
    x, y, a, ln = rng.random() * N, rng.random() * N, rng.normal(0.4, 0.45), rng.integers(20, 130)
    t = np.arange(ln)
    ix, iy = (x + np.cos(a) * t).astype(int) % N, (y + np.sin(a) * t).astype(int) % N
    scratch[iy, ix] = np.maximum(scratch[iy, ix], np.sin(np.pi * t / ln) * rng.uniform(0.4, 1.0))
scratch *= 1 - rust

steel = lin(tile("paint_albedo.png"))
steel = steel * (1 - 0.30 * grime - 0.22 * halo + 0.10 * mid + 0.05 * fine)[..., None]
steel = steel * (1 + 0.55 * scratch)[..., None]
steel = steel * (1 - run[..., None] * np.array([0.12, 0.42, 0.60]))        # stains take the blue out
hue = np.array([1.0, 0.27, 0.075])
spots = step(0.1, 0.7, noise(16)) * (1 - deep)
shade = np.clip(0.62 - 0.34 * deep + 0.36 * spots + 0.22 * fine + 0.18 * grit, 0.12, 1.0)[..., None]


def albedo(base, bright, much=rust):
    return srgb(base * (1 - much[..., None]) + hue * shade * bright * much[..., None])


rough = tile("paint_rough.png")[..., 0] + 0.16 * grime + 0.14 * halo + 0.14 * run - 0.07 * scratch + 0.03 * fine
rough = rough * (1 - rust) + (0.93 + 0.05 * grit) * rust
metal = (1 - 0.35 * run) * (1 - rust) + 0.1 * rust
h = 0.9 * rust * (0.6 + 0.4 * fine + 0.4 * grit) - 0.5 * pits - 0.25 * scratch
dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.55
dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.55
n = tile("paint_normal.png") * 2 - 1
n = np.stack([n[..., 0] * 0.8 - dx, n[..., 1] * 0.8 + dy, n[..., 2]], -1)
n = n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def save(name, a):
    Image.fromarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), optimize=True)


save("paint_steel_dark", albedo(steel / K, 1.0))
thin = np.maximum(step(edge + 0.05, edge + 0.09, field), 0.22 * rust)     # on pale paint every patch shows: only the middles rust through
save("paint_steel_light", albedo(steel, 0.85, thin))
save("paint_steel_rm", np.stack([rough, metal, np.zeros((N, N))], -1))
save("paint_steel_normal", n)
print("rust %.1f%%, mean rough %.3f, mean metal %.3f" % (rust.mean() * 100, rough.mean(), metal.mean()))
