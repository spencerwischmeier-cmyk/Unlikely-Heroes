"""sound497: what is heard for each thing Vesk's body does. python3 tools/sound497_sum.py <log.tsv> [log2.tsv ...]   (run from godot/)
Per event and floor: how many, how many silent, the sounds that start from 40 ms before to 60 ms after it (share, delay to a quarter of
the clip's peak), the loudest of them to the ear (A-weighted file level + volume), and how often the same file played as last time."""
import sys, subprocess, collections, os, re, numpy as np
f = np.arange(22051.).clip(1); f2 = f * f
W = (12194**2 * f2 * f2 / ((f2 + 20.6**2) * np.sqrt((f2 + 107.7**2) * (f2 + 737.9**2)) * (f2 + 12194**2)))**2 * 10**.2
OWN = re.findall(r'"(\w+)"', re.search(r'const OWN := \[(.*?)\]', open('scripts/level/sound497/sound497.gd').read(), re.S).group(1))
_c = {}
def clip(n):
    if n not in _c:
        x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', f'audio/sfx/{n}.ogg', '-f', 'f32le', '-ac', '1', '-ar', '44100', '-'], capture_output=True).stdout, np.float32)[:44100]
        X = np.abs(np.fft.rfft(x, 44100)).astype(float)**2; e = np.abs(x)
        _c[n] = (10 * np.log10((X * W).sum() / 1e5 + 1e-12), np.argmax(e > .25 * e.max()) / 44.1)
    return _c[n]
ev, snd = [], []
for k, path in enumerate([a for a in sys.argv[1:] if not a.startswith('--')]):
    for l in open(path):
        p = l.rstrip('\n').split('\t')
        if p[0] == 'E' and len(p) >= 10: ev.append((k * 1e6 + float(p[1]), p[2], p[3], float(p[4]), p[9]))
        elif p[0] == 'S' and len(p) >= 6: snd.append((k * 1e6 + float(p[1]), p[2], p[3], float(p[4])))
new = '--new' in sys.argv                    # the log is from a run with the pass on: re-cut clips
snd.sort(); T = np.array([s[0] for s in snd])
def size(e): return '' if e[1] != 'land' else (' step' if e[3] > -3 else ' small' if e[3] > -8 else ' mid' if e[3] > -14 else ' big')
G = collections.defaultdict(list)
for e in ev:
    hit = [s for s in snd[np.searchsorted(T, e[0] - .041):np.searchsorted(T, e[0] + .061)] if s[1] not in ('blaster', 'hook_lock')]
    G[(e[1] + size(e), e[2])].append((e, hit))
print(f'{"event":12s}{"floor":10s}{"n":>4s}{"silent":>7s}{"loudest A":>10s}{"late ms":>8s}{"same file":>10s}  sounds')
for (kind, fl), L in sorted(G.items()):
    loud, late, last, same, cnt, names = [], [], {}, [0, 0], collections.Counter(), collections.Counter()
    for e, hit in L:
        best = None
        for t, key, c, db in hit:
            n = 's497_' + c if new and c in OWN else c
            a, on = clip(n); names[key] += 1
            if best is None or a + db > best[0]: best = (a + db, (t - e[0]) * 1000 + on)
            if key in last: same[1] += 1; same[0] += last[key] == c
            last[key] = c
        if best: loud.append(best[0]); late.append(best[1])
    m = lambda x: f'{np.median(x):.0f}' if x else '-'
    print(f'{kind:12s}{fl:10s}{len(L):4d}{sum(not h for _, h in L):7d}{m(loud):>10s}{m(late):>8s}{f"{same[0]}/{same[1]}":>10s}  ' + ', '.join(f'{k} {v}' for k, v in names.most_common(7)))
print('\nsteps by floor set (all, running and walking)')
S = collections.defaultdict(list)
for t, key, c, db in snd:
    if key.startswith('step_'):
        a, on = clip('s497_' + c if new and c in OWN else c); S[key].append((a + db, on))
for k, v in sorted(S.items()): print(f'  {k:15s} n {len(v):4d}  A {np.median([x[0] for x in v]):5.1f} ({np.percentile([x[0] for x in v], 10):.1f}..{np.percentile([x[0] for x in v], 90):.1f})  lead-in ms max {max(x[1] for x in v):.0f}')
