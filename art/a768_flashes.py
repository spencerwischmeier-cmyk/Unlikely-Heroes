"""Counts flashes in the films a768_bench.gd (godot/scripts/level/a768) makes: a768_flashes.py <dir>. A flash = a rise and a fall of 10 % of full
white or more with the darker end under 0.8 (WCAG 2.3.1). Whole picture part that changes, and the worst 16 px block."""
import sys, json, numpy as np
d = sys.argv[1]; films = json.load(open(d + '/films.json'))
lut = np.arange(256) / 255.0; lut = np.where(lut <= 0.04045, lut / 12.92, ((lut + 0.055) / 1.055) ** 2.4).astype(np.float32)
def flashes(v, step=0.1, fps=60):
    """most flashes in any one second of a brightness series"""
    lo = hi = v[0]; up = False; ends = []
    for i, x in enumerate(v):
        if up:
            hi = max(hi, x)
            if hi - x >= step: up = False; lo = x; ends.append(i)
        else:
            lo = min(lo, x)
            if x - lo >= step and lo < 0.8: up = True; hi = x
    return max([sum(e <= f < e + fps for f in ends) for e in ends], default=0)
print(f"{'film':24s}{'mean lo..hi':>16s}{'mean/s':>8s}{'block/s':>9s}{'block swing':>12s}{'moves/s':>9s}")
for n, (w, h, c) in films.items():
    a = np.fromfile(f'{d}/{n}.rgb', np.uint8).reshape(c, h, w, 3)
    y = np.stack([lut[f] @ np.array([.2126, .7152, .0722], np.float32) for f in a])
    b = y[:, :h // 16 * 16, :w // 16 * 16].reshape(c, h // 16, 16, w // 16, 16).mean((2, 4))
    sw = np.ptp(b, 0)
    on = sw > 0.3 * sw.max() if sw.max() > 0.004 else np.ones_like(sw, bool)
    m = b[:, on].mean(1)
    fl = np.array([flashes(b[:, i, j]) for i in range(b.shape[1]) for j in range(b.shape[2])])
    # moves: quick brightness turns of the changing part at a quarter of its own swing, however small
    r = flashes(m, max(0.002, 0.25 * np.ptp(m)))
    print(f"{n:24s}{m.min():8.3f}{m.max():8.3f}{flashes(m):8d}{fl.max():9d}{sw.max():12.3f}{r:9d}")
