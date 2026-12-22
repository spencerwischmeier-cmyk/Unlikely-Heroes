"""sound499: how far each footstep take is from its set's A-weighted middle, with every trim in the game on it. From godot/:
python3 tools/sound499_trims.py    (before = without sound499's TRIM, now = with it)"""
import sys, re, glob, os, io, contextlib, collections, numpy as np
sys.path.insert(0, 'tools'); sys.argv = ['x']
with contextlib.redirect_stdout(io.StringIO()): import sound497_sum as s
def table(path, name):
    t = open(path).read().split('const ' + name)[1]; t = t[t.index('{'):t.index('}')]
    return {k: float(v) for k, v in re.findall(r'"(\w+)": (-?[\d.]+)', t)}
FILES = [table('scripts/snd.gd', 'FILE_TRIM'), table('scripts/level/vesksnd401/vesksnd401.gd', 'FILE'), table('scripts/level/sound497/sound497.gd', 'TRIM')]
NOW = table('scripts/level/sound499/sound499.gd', 'TRIM')
G = collections.defaultdict(dict)
for p in glob.glob('audio/sfx/step_*.ogg'):
    n = os.path.basename(p)[:-4]
    G[re.sub(r'_\d+$', '', n)][n] = s.clip('s497_' + n if n in s.OWN else n)[0] + sum(t.get(n, 0) for t in FILES)
for g, d in sorted(G.items()):
    m = np.median(list(d.values())); a = [x - m for x in d.values()]; b = [x - m + NOW.get(k, 0) for k, x in d.items()]
    print(f'{g:14s} takes {len(d)}  before {min(a):+.1f}..{max(a):+.1f} dB   now {min(b):+.1f}..{max(b):+.1f} dB')
