#!/usr/bin/env python3
"""crisp337 scorer: finds UI that is not drawn at the screen's own resolution.
Input: two flat shots (`--crisp337-flat`, the UI over the clear colour) of the same screen at two 16:9 sizes, e.g.
1080p and 4K. The UI layout is identical in virtual units (canvas_items stretch), so each 16x16 virtual tile is
compared between the two.
Edge width of a tile = its contrast (p99 - p1 luminance) / its steepest gradient (p99.5), in screen pixels. Text and
vector shapes drawn natively keep an edge about 1 px wide at any size. A bitmap stretched up (a glyph cache at the
wrong size, a small texture, text under a scale transform) gets edges as wide as the stretch: the width grows with
the screen.
A tile is SOFT when at the big size its edge is > 1.7 px and > 1.5x its width at the small size; it needs contrast
> 0.25 at both sizes.
Usage: c337_score.py <dir> <small_tag> <big_tag> [--sheet out_dir]   (pairs every <tag>_<screen>.png)
"""
import sys, os, glob
import numpy as np
from PIL import Image, ImageDraw

def lum(a): return (a[..., 0] * 0.2126 + a[..., 1] * 0.7152 + a[..., 2] * 0.0722) / 255.0

def width(a):
    if a.shape[0] < 4 or a.shape[1] < 4: return None, 0
    g = np.hypot(np.diff(a, axis=1)[:-1], np.diff(a, axis=0)[:, :-1])
    C = np.percentile(a, 99) - np.percentile(a, 1)
    gp = np.percentile(g, 99.5)
    if C < 0.25 or gp < 1e-3: return None, C
    return C / gp, C

def tiles(img, s, T=16):
    H, W = img.shape
    vw, vh = W / s, H / s
    out = {}
    for ty in range(int(vh // T)):
        for tx in range(int(vw // T)):
            x0, y0 = int(round(tx * T * s)), int(round(ty * T * s))
            x1, y1 = int(round((tx + 1) * T * s)), int(round((ty + 1) * T * s))
            out[(tx, ty)] = width(img[y0:y1, x0:x1])
    return out

def main():
    a = sys.argv[1:]
    d, sm, bg = a[0], a[1], a[2]
    sheet = a[a.index('--sheet') + 1] if '--sheet' in a else None
    tot = {}
    for p in sorted(glob.glob(os.path.join(d, f'{sm}_*.png'))):
        screen = os.path.basename(p)[len(sm) + 1:-4]
        q = os.path.join(d, f'{bg}_{screen}.png')
        if not os.path.exists(q): continue
        A = np.asarray(Image.open(p).convert('RGB'), float); B = np.asarray(Image.open(q).convert('RGB'), float)
        sa, sb = A.shape[0] / 900.0, B.shape[0] / 900.0
        ta, tb = tiles(lum(A), sa), tiles(lum(B), sb)
        soft, n, ws = [], 0, []
        for k, (wb, cb) in tb.items():
            wa, ca = ta.get(k, (None, 0))
            if wa is None or wb is None: continue
            n += 1; ws.append(wb)
            if wb > 1.7 and wb > 1.5 * wa: soft.append((k, wa, wb))
        tot[screen] = (n, len(soft))
        print(f'{screen:<20} tiles {n:>5}  big-size median edge {np.median(ws) if ws else 0:.2f} px  soft {len(soft):>4}')
        if sheet and soft:
            os.makedirs(sheet, exist_ok=True)
            im = Image.open(q).convert('RGB'); dr = ImageDraw.Draw(im)
            for (tx, ty), wa, wb in soft:
                dr.rectangle([tx * 16 * sb, ty * 16 * sb, (tx + 1) * 16 * sb, (ty + 1) * 16 * sb], outline=(255, 0, 255), width=3)
            im.resize((im.width // 2, im.height // 2)).save(os.path.join(sheet, f'soft_{screen}.jpg'), quality=85)
    print('all', sum(v[0] for v in tot.values()), 'tiles, soft', sum(v[1] for v in tot.values()))

if __name__ == '__main__':
    main()
