# reads g661_bench.gd's frames: python3 g661_score.py <--empty dir> <dir> ... (needs numpy, scipy). trail = how much of the thing's own colour is left
# where it was in the last 6 frames; rough = everything that is different there, the wall's detail settling again included; wrong = how far the thing itself is from a perfect picture of the same instant;
# all = the whole picture's error, trail and thing together, against the thing's own contrast.
import sys, glob, os, numpy as np
from collections import defaultdict
from scipy import ndimage as nd
W, H = 320, 180
def load(d):
    r = defaultdict(list)
    for f in sorted(glob.glob(d + "/*.bin")): r[os.path.basename(f)[:-7]].append(np.fromfile(f, np.uint8).reshape(2, H, W, 3).astype(np.float32))
    return r
def score(fr, empty):      # both in % of the thing's contrast against the wall
    B = np.median([e[1] for e in empty], 0); d = [nd.uniform_filter(np.abs(a[1] - B).mean(2), 2) for a in fr]
    M = [nd.maximum_filter(x > 8, 3) for x in d]; g = []; r = []; e = []; f = []; still = np.median([a[0] for a in empty], 0)
    for t in range(6, len(fr)):
        now = M[t]
        if now.sum() < 10: continue      # (it has left the picture)
        trail = np.any(M[t - 6:t], 0) & ~nd.maximum_filter(now, 3); c = d[t][now].mean()
        # what is left of the thing where it was a moment ago: the change from the bare wall's own picture
        if trail.sum() > 10:
            col = np.median(fr[t][1][d[t] > 0.6 * d[t].max()], 0); w = (col - still)[trail]; r.append(((fr[t][0] - still)[trail] * w).sum() / (w * w).sum())
            g.append(np.abs(nd.uniform_filter((fr[t][0] - still).mean(2), 3))[trail].mean() / c)
        e.append(np.abs(nd.uniform_filter((fr[t][0] - fr[t][1] - still + B).mean(2), 3)).sum() / np.abs((fr[t][1] - B).mean(2)).sum())
        f.append(np.abs(nd.uniform_filter((fr[t][0] - fr[t][1]).mean(2), 3))[now].mean() / c)
    return 100 * np.mean(r) if r else 0.0, 100 * np.mean(g) if g else 0.0, 100 * np.mean(f), 100 * np.mean(e)
if __name__ == "__main__":
    E = load(sys.argv[1]); ds = [(d, load(d)) for d in sys.argv[2:]]
    for k in sorted(set().union(*[r.keys() for _, r in ds])):
        print("%-14s" % k + "   ".join("%s: trail %5.1f%% rough %5.1f%% wrong %5.1f%% all %5.1f%%" % ((d.rstrip('/').split('/')[-1],) + score(r[k], E[k])) for d, r in ds if k in r))
