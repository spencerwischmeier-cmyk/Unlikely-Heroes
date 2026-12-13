#!/usr/bin/env python3
"""crisp337 stair-step counter. For each screen shot pair (before dir, after dir, same tag), counts hard steps:
neighbouring pixels whose luminance jumps by more than 0.35 with no in-between pixel, on edges that are neither
horizontal nor vertical (a slanted or curved edge drawn without smoothing is a run of hard steps; a smoothed one has
in-between pixels). Axis-aligned edges are left out: they are hard in both and read as crisp.
Usage: c337_jag.py <before_dir> <after_dir> <tag>"""
import sys, os, glob
import numpy as np
from PIL import Image

def lum(p): a = np.asarray(Image.open(p).convert('RGB'), float) / 255; return a[..., 0] * .2126 + a[..., 1] * .7152 + a[..., 2] * .0722

def steps(L):
    dx = np.abs(np.diff(L, axis=1))[:-1, :]; dy = np.abs(np.diff(L, axis=0))[:, :-1]
    # a step that is slanted: both a horizontal and a vertical jump close by (2x2 window)
    hx = dx > 0.35; hy = dy > 0.35
    return int((hx & hy).sum()), int(((dx > 0.08) & (dy > 0.08)).sum())

b, a, tag = sys.argv[1:4]
tb = ta = 0
for p in sorted(glob.glob(os.path.join(b, f'{tag}_*.png'))):
    q = os.path.join(a, os.path.basename(p))
    if not os.path.exists(q): continue
    sb, nb = steps(lum(p)); sa, na = steps(lum(q))
    tb += sb; ta += sa
    print(f'{os.path.basename(p)[len(tag)+1:-4]:<20} hard slanted steps {sb:>6} -> {sa:>6}  ({100*(sa-sb)/max(1,sb):+.0f}%)')
print(f'all {tb} -> {ta} ({100*(ta-tb)/max(1,tb):+.0f}%)')
