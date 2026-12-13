#!/usr/bin/env python3
"""seams340: contact sheet of a recorder run made with --seams340-frames (96x54 RGB per frame in <tag>.rgb).
usage: s340_sheet.py <tag-prefix> <out.png> [first frame] [last frame] [title]
Each tile is labelled with its frame, time and the last event before it."""
import sys, json
from PIL import Image, ImageDraw
pre, out = sys.argv[1], sys.argv[2]
f0 = int(sys.argv[3]) if len(sys.argv) > 3 else 1
f1 = int(sys.argv[4]) if len(sys.argv) > 4 else 10 ** 9
title = sys.argv[5] if len(sys.argv) > 5 else pre
W, H, S = 96, 54, 3
raw = open(pre + '.rgb', 'rb').read()
rows, evs = [], []
for l in open(pre + '.jsonl'):
    try: d = json.loads(l)
    except ValueError: continue
    (evs if 'ev' in d else rows).append(d)
tiles = []
for i, r in enumerate(rows):
    if not (f0 <= r['fr'] <= f1) or (i + 1) * W * H * 3 > len(raw): continue
    im = Image.frombytes('RGB', (W, H), raw[i * W * H * 3:(i + 1) * W * H * 3]).resize((W * S, H * S), Image.NEAREST)
    last = [e for e in evs if e['t'] <= r['t'] + 0.001 and e['ev'] not in ('acut', 'handoff', 'rec_start')]
    lab = f"fr {r['fr']}  t {r['t']:.1f}s  " + (last[-1]['ev'] if last else '')
    tiles.append((im, lab))
cols = 4
sheet = Image.new('RGB', (cols * W * S, 24 + ((len(tiles) + cols - 1) // cols) * (H * S + 18)), (20, 20, 24))
d = ImageDraw.Draw(sheet); d.text((6, 6), title, fill=(255, 255, 255))
for k, (im, lab) in enumerate(tiles):
    x, y = (k % cols) * W * S, 24 + (k // cols) * (H * S + 18)
    sheet.paste(im, (x, y + 16)); d.text((x + 4, y + 2), lab, fill=(230, 230, 160))
sheet.save(out); print(out, len(tiles), 'frames')
