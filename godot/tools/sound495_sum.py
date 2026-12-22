#!/usr/bin/env python3
"""sound495: reads a --sound495-probe directory (rows*.tsv + <island>.wav): per island the recorded level (RMS dBFS, music and voice
muted), the loops heard (within 24 dB of the loudest, mean level), the one-shots heard, and how strongly the ambience repeats.
   python3 tools/sound495_sum.py <dir> [--loops] [--cmp <other dir>]
"repeat" = the highest autocorrelation of the band envelopes at lags of 5-20 s (needs recordings of 40 s or more: 0 = never
the same twice, 1 = an exact loop)."""
import collections, glob, os, sys, wave
import numpy as np

def load(f):
    w = wave.open(f); a = np.frombuffer(w.readframes(w.getnframes()), dtype='<i2').reshape(-1, w.getnchannels()).astype(np.float32) / 32768
    return a, w.getframerate()

def rms(a): return 10 * np.log10((a ** 2).mean() + 1e-12)

def repeat(a, sr):
    x = a.mean(1); n, h = 2048, 1024
    fr = np.lib.stride_tricks.sliding_window_view(x, n)[::h] * np.hanning(n).astype(np.float32)
    p = np.abs(np.fft.rfft(fr, axis=1)) ** 2; fq = np.fft.rfftfreq(n, 1 / sr)
    ed = np.geomspace(120, 12000, 17)
    e = np.log10(np.stack([p[:, (fq >= lo) & (fq < hi)].sum(1) for lo, hi in zip(ed[:-1], ed[1:])], 1) + 1e-9)
    k = int(1.5 * sr / h)                       # leave out the slow drift: only the texture / events count
    c = np.cumsum(np.vstack([np.zeros(16), e]), 0); m = (c[2 * k:] - c[:-2 * k]) / (2 * k); e = e[k:k + len(m)] - m
    fps = sr / h; best = (0.0, 0.0)
    for lag in range(int(5 * fps), min(int(20 * fps), len(e) - int(15 * fps))):
        u, v = e[:-lag], e[lag:]
        r = float((u * v).sum() / np.sqrt((u * u).sum() * (v * v).sum() + 1e-12))
        if r > best[0]: best = (r, lag / fps)
    return best

def read(d):
    loops = collections.defaultdict(lambda: collections.defaultdict(list)); shots = collections.defaultdict(list); area = {}
    for f in sorted(glob.glob(d + '/rows*.tsv')):
        for l in open(f):
            c = l.rstrip('\n').split('\t')
            if c[0] == 'LOOP': loops[c[1]][c[2]].append((float(c[3]), float(c[4]), float(c[5])))
            elif c[0] == 'SHOT': shots[c[1]].append((c[2], float(c[3]), float(c[4]), float(c[5])))
            elif c[0] == 'SPOT': area[c[1]] = c[2]
    return loops, shots, area

if __name__ == '__main__':
    d = sys.argv[1]; loops, shots, area = read(d)
    other = sys.argv[sys.argv.index('--cmp') + 1] if '--cmp' in sys.argv else ''
    for n in sorted(area, key=lambda k: (area[k], k)):
        a, sr = load(f'{d}/{n}.wav'); secs = len(a) / sr
        rp = repeat(a, sr) if secs > 34 else None
        lv = sorted(((max(x[0] for x in v), k, v[0][1], v[0][2]) for k, v in loops[n].items()), reverse=True)
        s = [x for x in shots[n] if x[1] > -45]
        line = f'{area[n]:9s} {n:20s} {rms(a):6.1f} dB  loops {sum(1 for x in lv if x[0] > lv[0][0] - 24) if lv else 0:2d}  shots/min {60 * len(s) / secs:4.0f} kinds {len(set(x[0] for x in s)):2d}'
        if rp: line += f'  repeat {rp[0]:.2f} @{rp[1]:.1f}s'
        if other and os.path.exists(f'{other}/{n}.wav'): line += f'   (other {rms(load(f"{other}/{n}.wav")[0]):6.1f} dB)'
        print(line)
        if '--loops' in sys.argv:
            print('      L ' + ' '.join(f'{k}:{db:.0f}@{dist:.0f}m' for db, k, dist, ln in lv[:9]))
            cnt = collections.Counter(x[0] for x in s); print('      S ' + ' '.join(f'{k}x{c}' for k, c in cnt.most_common(10)))
