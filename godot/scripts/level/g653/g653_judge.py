#!/usr/bin/env python3
"""g653: reads g653_bench.gd's pictures. python3 g653_judge.py <list.json> <out dir> [rows]
speck  part of the piece's sunlit pixels drawn dark although the ray to the sun is free (acne, peter-panned neighbours)
leak   part of the piece's shaded pixels (facing the sun, something in the way) drawn lit
gap    part of the floor's shadow drawn lit
Pixels within EDGE of a border between true light and shade, or of the piece's outline, are left out: the soft edge belongs there."""
import json, sys, os, numpy as np
from PIL import Image
EDGE = 3
def near(m, n):
    o = m.copy()
    for _ in range(n):
        q = o.copy(); q[1:] |= o[:-1]; q[:-1] |= o[1:]; q[:, 1:] |= o[:, :-1]; q[:, :-1] |= o[:, 1:]; o = q
    return o
def judge(d, i, v):
    im = np.asarray(Image.open(f"{d}/{i}_{v}.png"))[::2, ::2].astype(int)
    r = np.fromfile(f"{d}/{i}_{v}.ray", np.uint8).reshape(im.shape[:2])
    ed = np.zeros(r.shape, bool)
    a = r[1:] != r[:-1]; ed[1:] |= a; ed[:-1] |= a
    a = r[:, 1:] != r[:, :-1]; ed[:, 1:] |= a; ed[:, :-1] |= a
    ok = ~near(ed, EDGE)
    lit = im[..., 0]; face = im[..., 1]
    toward = face > 70          # screen value of about 0.06 (4 degrees off edge-on); below that the light is weak anyway
    # red is a screen value: 215 = two thirds of the light, 128 = a fifth
    sp = ok & (r == 3) & toward & (lit < 215); lk = ok & (r == 4) & toward & (lit > 128); gp = ok & (r == 2) & (lit > 128)
    fs = ok & (r == 1) & (lit < 215)
    A = lambda m: int(m.sum())
    return dict(speck=A(sp), lit=A((r == 3) & toward), leak=A(lk), shade=A((r == 4) & toward), gap=A(gp), floor=A(r == 2), fspeck=A(fs), masks=(sp, lk, gp, fs), im=im, r=r)
if __name__ == "__main__":
    L = {l["id"]: l for l in json.load(open(sys.argv[1]))}; d = sys.argv[2]; n = int(sys.argv[3]) if len(sys.argv) > 3 else 25
    R = []
    for f in sorted(os.listdir(d)):
        if f.endswith(".ray"):
            i, v = map(int, f[:-4].split("_")); j = judge(d, i, v); j.pop("masks"); j.pop("im"); j.pop("r"); R.append((i, v, j))
    print(len(R), "pictures")
    for k, base in (("speck", "lit"), ("leak", "shade"), ("gap", "floor"), ("fspeck", "floor")):
        S = sorted(R, key=lambda e: -e[2][k]); tot = sum(e[2][k] for e in R)
        print(f"== {k}: {tot} px in all, {sum(e[2][k] > 60 for e in R)} pictures over 60 px")
        for i, v, j in S[:n]:
            if j[k]: print(f"  {i:5d}_{v} {j[k]:6d} px {100*j[k]/max(1,j[base]):5.1f}%  n={L[i]['n']:<4d} {L[i]['size'][7:]:32s} {L[i]['path'][:60]} {','.join(L[i]['mats'])[:50]}")
