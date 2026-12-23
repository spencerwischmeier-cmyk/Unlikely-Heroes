"""g810: pictures for the docks' and plaza's floor up close (python3 g810_gen.py <textures/g810>).
slab: four relaid paving stones with sunk dark joints; grate: an iron drain grate; lane: worn yellow floor paint, 4 m long, tiles along x;
mat: worn hazard stripes, 4 stripes to a tile along x; foot: grime at the foot of a wall, v = 0 at the wall, tiles along x."""
import sys
import numpy as np
from PIL import Image

out = sys.argv[1]
rng = np.random.default_rng(810)


def noise(h, w, cells_y, cells_x, octaves=5, fall=0.55):
    """value noise that tiles both ways, 0..1"""
    s = np.zeros((h, w)); amp = 1.0; tot = 0.0
    for _ in range(octaves):
        cy, cx = min(cells_y, h // 2), min(cells_x, w // 2)
        g = rng.random((cy, cx))
        y = np.arange(h) * cy / h; x = np.arange(w) * cx / w
        y0 = y.astype(int); x0 = x.astype(int)
        fy = (y - y0)[:, None]; fx = (x - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = g[y0][:, x0]; b = g[y0][:, (x0 + 1) % cx]; c = g[(y0 + 1) % cy][:, x0]; d = g[(y0 + 1) % cy][:, (x0 + 1) % cx]
        s += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        tot += amp; amp *= fall; cells_y *= 2; cells_x *= 2
    s /= tot
    return (s - s.min()) / (s.max() - s.min())


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, rgb, a):
    im = np.dstack([np.broadcast_to(rgb, a.shape + (3,)) if np.ndim(rgb) == 3 else np.repeat(rgb[..., None], 3, 2), a])
    Image.fromarray((np.clip(im, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{out}/{name}.png")


def normal(name, height, k):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * k; dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * k
    n = np.dstack([-dx, dy, np.ones_like(height)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8), "RGB").save(f"{out}/{name}_n.png")


def slab(s=512):
    y, x = np.mgrid[0:s, 0:s] + 0.5
    warp = (noise(s, s, 24, 24, 4) - 0.5) * 7
    # distance to the nearest joint, in pixels: the outer edge and the two middle lines
    d = np.full((s, s), 1e9)
    for line in (6.0, s / 2, s - 6.0):
        d = np.minimum(d, np.minimum(np.abs(x - line), np.abs(y - line)))
    d = d + warp
    stone = step(2.5, 7.0, d)
    chip = step(0.72, 0.8, noise(s, s, 14, 14, 4)) * step(34, 6, d)          # broken corners and edges
    stone *= 1 - chip * 0.85
    q = (x > s / 2).astype(int) + 2 * (y > s / 2).astype(int)
    tone = np.array([1.0, 0.86, 0.9, 1.06])[q]
    mott = noise(s, s, 6, 6, 6); grain = noise(s, s, 128, 128, 2)
    pits = step(0.8, 0.9, noise(s, s, 60, 60, 2))
    lum = tone * (0.78 + 0.3 * mott + 0.16 * (grain - 0.5)) * (1 - 0.35 * pits)
    lum *= 0.82 + 0.18 * step(4, 26, d)
    rgb = lum * stone + 0.1 * (1 - stone)
    inside = step(0.5, 3.0, np.minimum(np.minimum(x, s - x), np.minimum(y, s - y)) + warp * 0.3)
    a = (0.62 * stone + 0.86 * (1 - stone)) * inside
    save("slab", rgb * 0.9, a)
    normal("slab", stone * 1.0 + 0.12 * mott + 0.05 * grain - 0.15 * pits, 1.6)


def grate(w=256, h=192):
    y, x = np.mgrid[0:h, 0:w] + 0.5
    e = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y))
    frame = step(2, 4, e) * step(21, 19, e)
    bars = step(6.5, 5.0, np.abs((x - 20) % 24 - 12)) * step(19, 21, e)
    cross = step(5.5, 4.0, np.abs(y - h / 2)) * step(19, 21, e)
    iron = np.maximum(np.maximum(frame, bars), cross)
    n = noise(h, w, 12, 16, 5); g = noise(h, w, 64, 64, 2)
    worn = step(0.5, 0.75, n)
    lum = iron * (0.3 + 0.2 * worn + 0.12 * (g - 0.5)) + (1 - iron) * (0.025 + 0.03 * n)
    rust = step(0.62, 0.8, noise(h, w, 8, 10, 5))[..., None] * iron[..., None] * 0.6
    rgb = lum[..., None] * np.array([1.0, 1.02, 1.06]) * (1 - rust) + np.array([0.33, 0.19, 0.11]) * rust
    save("grate", rgb, step(0.5, 3, e + (n - 0.5) * 3))
    normal("grate", iron + 0.1 * n, 2.2)


def wear(h, w, cy, cx, edge_px):
    """how much paint is left"""
    y = np.arange(h)[:, None] + 0.5
    n = noise(h, w, cy, cx, 6, 0.62); fine = noise(h, w, h // 4, w // 4, 2)
    e = np.minimum(y, h - y) + (n - 0.5) * edge_px * 2.4
    left = step(edge_px * 0.35, edge_px * 0.8, e)
    return left * (1 - step(0.63, 0.7, n * 0.85 + fine * 0.15)) * (0.88 + 0.12 * fine), n


def lane(w=1024, h=64):
    p, n = wear(h, w, 4, 64, 7)
    lum = 0.84 + 0.16 * n
    save("lane", lum[..., None] * np.array([0.93, 0.7, 0.17]), p * 0.93)


def mat(w=512, h=256):
    p, n = wear(h, w, 10, 20, 9)
    y, x = np.mgrid[0:h, 0:w]
    t = ((x + y) / w * 4) % 1.0
    yel = step(0.0, 0.02, t) * step(0.5, 0.48, t)
    c = yel[..., None] * np.array([0.93, 0.7, 0.17]) + (1 - yel[..., None]) * np.array([0.07, 0.07, 0.08])
    save("mat", c * (0.84 + 0.16 * n)[..., None], p * 0.93)


def foot(w=1024, h=128):
    v = (np.arange(h)[:, None] + 0.5) / h
    n = noise(h, w, 4, 32, 6, 0.6); m = noise(h, w, 2, 10, 4)
    reach = 0.38 + 0.6 * m
    a = np.clip(1 - v / reach, 0, 1) ** 1.5 * (0.55 + 0.6 * n) + 0.75 * np.exp(-v / 0.055)
    a = np.clip(a, 0, 1) * step(1.0, 0.8, v)
    save("foot", np.full((h, w), 1.0), a)


slab(); grate(); lane(); mat(); foot()
