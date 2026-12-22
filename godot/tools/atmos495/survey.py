#!/usr/bin/env python3
"""atmos495 survey table: for every still in <dir> (atmos495_shots.gd), the share of 'flat' 24x24 blocks
(luma spread under 3/255 and no edge: empty sky or plain fog) outside the HUD corners, joined with the in-game
motion share from views.tsv. Usage: survey.py <dir> [<dir_after>] -> markdown table on stdout (sorted emptiest first).
Optional sheet: survey.py --sheet <out.png> <dir_before> <dir_after> name1,name2,... (before left, after right)."""
import sys, os, csv
import numpy as np
from PIL import Image, ImageStat

def flat_share(path):
    """share of 24x24 blocks with no feature: after removing the block's own smooth gradient (a plane fit), the luma
    left over spreads less than 2.5/255 rms (bare sky gradient, plain fog, untextured haze)."""
    a = np.asarray(Image.open(path).convert('L'), dtype=np.float32)
    h, w = a.shape
    B = 24; n = 0; f = 0
    yy, xx = np.mgrid[0:B, 0:B]
    A = np.stack([np.ones(B * B), xx.ravel(), yy.ravel()], 1)
    P = np.linalg.pinv(A)
    for y in range(0, h - B + 1, B):
        for x in range(0, w - B + 1, B):
            # skip the HUD corners (top-left/top-right status, bottom-right weapon)
            if (y < h * 0.14 and (x < w * 0.28 or x > w * 0.82)) or (y > h * 0.84 and x > w * 0.72): continue
            v = a[y:y + B, x:x + B].ravel()
            r = v - A @ (P @ v)
            n += 1
            if r.std() < 2.5: f += 1
    return f / max(1, n)

def motion(d):
    m = {}
    p = os.path.join(d, 'views.tsv')
    if os.path.exists(p):
        for r in csv.DictReader(open(p), delimiter='\t'): m[r['name']] = float(r['motion'])
    return m

def sheet(out, a, b, names):
    rows = []
    for nm in names:
        ia = Image.open(os.path.join(a, nm + '.png')).resize((640, 360)); ib = Image.open(os.path.join(b, nm + '.png')).resize((640, 360))
        rows.append((ia, ib))
    W = Image.new('RGB', (1284, 364 * len(rows)), (255, 255, 255))
    for i, (ia, ib) in enumerate(rows):
        W.paste(ia, (0, i * 364)); W.paste(ib, (644, i * 364))
    W.save(out)

if __name__ == '__main__':
    if sys.argv[1] == '--sheet':
        sheet(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5].split(',')); sys.exit()
    d = sys.argv[1]; d2 = sys.argv[2] if len(sys.argv) > 2 else None
    m = motion(d); m2 = motion(d2) if d2 else {}
    rows = []
    for fn in sorted(os.listdir(d)):
        if not fn.endswith('.png'): continue
        nm = fn[:-4]
        r = [nm, flat_share(os.path.join(d, fn)), m.get(nm, -1)]
        if d2 and os.path.exists(os.path.join(d2, fn)): r += [flat_share(os.path.join(d2, fn)), m2.get(nm, -1)]
        rows.append(r)
    rows.sort(key=lambda r: -r[1])
    if d2:
        print('| view | flat before | flat after | motion before | motion after |'); print('|---|---|---|---|---|')
        for r in rows:
            if len(r) > 3: print('| %s | %.0f%% | %.0f%% | %.1f%% | %.1f%% |' % (r[0], r[1] * 100, r[3] * 100, r[2] * 100, r[4] * 100))
    else:
        print('| view | flat | motion |'); print('|---|---|---|')
        for r in rows: print('| %s | %.0f%% | %.1f%% |' % (r[0], r[1] * 100, r[2] * 100))
