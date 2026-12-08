#!/usr/bin/env python3
"""Adds a face rig to godot/models/vesk.glb (numpy + Pillow only; edits the glTF directly, so every existing
bone, rest pose and animation stays byte-identical).

  python3 art/meshy/build_vesk_face.py [in.glb] [out.glb]     (defaults: godot/models/vesk.glb in place)

What it does
  * slices the mouth line open (a slit that is closed at rest, welded at both corners) and builds a small mouth
    bag behind it (teeth bands, dark palate, pink tongue floor) in the SAME mesh/material (UVs point at colour
    patches of the existing atlas), so the model is still one draw call.
  * appends 9 bones under `head` (existing joints keep their indices): jaw, lip_up, lip_corner.L/R, brow.L/R,
    lid.L/R and re-weights the head vertices near them.
Idempotent guard: refuses to run if the file already has a `jaw` joint (git checkout the original to rebuild).
Rest pose of the mesh is unchanged (weights only add influence, new bones sit at identity under `head`).
"""
import json, struct, sys, io, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '../../godot/models/vesk.glb')
DST = sys.argv[2] if len(sys.argv) > 2 else SRC
CT = {5126: ('<f4', 4), 5125: ('<u4', 4), 5121: ('u1', 1), 5123: ('<u2', 2)}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}

def load(p):
    b = open(p, 'rb').read()
    jl = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    o = 20 + jl
    bl = struct.unpack('<I', b[o:o + 4])[0]
    return j, b[o + 8:o + 8 + bl]

def acc(j, binb, i):
    a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    dt, _ = CT[a['componentType']]; n = NC[a['type']]
    o = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    return np.frombuffer(binb, dtype=dt, count=a['count'] * n, offset=o).reshape(a['count'], n).copy()

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

j, B = load(SRC)
sk = j['skins'][0]
jn = [j['nodes'][i]['name'] for i in sk['joints']]
if 'jaw' in jn: sys.exit('already has a face rig: restore the original vesk.glb first')
prim = j['meshes'][0]['primitives'][0]
at = prim['attributes']
P = acc(j, B, at['POSITION']); N = acc(j, B, at['NORMAL']); UV = acc(j, B, at['TEXCOORD_0'])
J = acc(j, B, at['JOINTS_0']).astype(np.int32); W = acc(j, B, at['WEIGHTS_0'])
I = acc(j, B, prim['indices']).reshape(-1, 3)
nv0 = len(P)
ibm = acc(j, B, sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)   # row-major, bind-world -> bone
head_i = jn.index('head')

# ---------------------------------------------------------------------------------------------- mouth cut
XC = 0.090                                     # slit half-length; beyond it the lips are welded (the mouth corners)
def f_mouth(x): return 1.356 + 0.014 * (x / 0.092) ** 2
Pl = [tuple(p) for p in P]; Nl = [tuple(n) for n in N]; UVl = [tuple(u) for u in UV]
Jl = [tuple(x) for x in J]; Wl = [tuple(x) for x in W]
side = [0] * nv0          # 0 normal, +1 upper lip copy, -1 lower lip copy
def dval(p): return p[1] - f_mouth(p[0])
def newv(src_a, src_b, t, which):
    pa, pb = np.array(Pl[src_a]), np.array(Pl[src_b])
    p = pa + (pb - pa) * t
    n = np.array(Nl[src_a]) * (1 - t) + np.array(Nl[src_b]) * t; n /= (np.linalg.norm(n) + 1e-9)
    uv = np.array(UVl[src_a]) * (1 - t) + np.array(UVl[src_b]) * t
    k = src_a if t < 0.5 else src_b
    Pl.append(tuple(p)); Nl.append(tuple(n)); UVl.append(tuple(uv)); Jl.append(Jl[k]); Wl.append(Wl[k]); side.append(which)
    return len(Pl) - 1
cache = {}
cut_pairs = []            # (top_idx, bot_idx) per crossing, in order of creation
def cross(a, b):
    key = (min(a, b), max(a, b))
    if key in cache: return cache[key]
    da, db = dval(Pl[a]), dval(Pl[b])
    t = da / (da - db)
    px = Pl[a][0] + (Pl[b][0] - Pl[a][0]) * t
    if abs(px) >= XC:
        v = newv(a, b, t, 0); r = (v, v)
    else:
        top = newv(a, b, t, +1); bot = newv(a, b, t, -1); r = (top, bot)
    cache[key] = r; cut_pairs.append(r)
    return r
out_tris = []
for tri in I:
    pts = [Pl[v] for v in tri]
    c = np.mean(pts, 0)
    if not (abs(c[0]) < 0.17 and abs(c[1] - 1.37) < 0.05 and c[2] > 0.2 and all(p[2] > 0.15 for p in pts)):
        out_tris.append(tuple(tri)); continue
    d = [dval(p) for p in pts]
    pos = [x >= 0 for x in d]
    if all(pos) or not any(pos): out_tris.append(tuple(tri)); continue
    # one vertex alone on its side
    lone = [i for i in range(3) if pos.count(pos[i]) == 1][0]
    a = tri[lone]; b = tri[(lone + 1) % 3]; c2 = tri[(lone + 2) % 3]
    ab = cross(a, b); ac = cross(a, c2)
    alone_top = pos[lone]
    pick = (lambda pr: pr[0]) if alone_top else (lambda pr: pr[1])        # copy belonging to the lone vertex's side
    other = (lambda pr: pr[1]) if alone_top else (lambda pr: pr[0])
    out_tris.append((a, pick(ab), pick(ac)))
    # quad on the other side: b, c2, ac', ab'
    out_tris.append((b, c2, other(ac))); out_tris.append((b, other(ac), other(ab)))
print('cut crossings', len(cut_pairs), 'new verts', len(Pl) - nv0)

# chain of slit vertices ordered by x, including the first welded one past each end
pairs = sorted(cut_pairs, key=lambda pr: Pl[pr[0]][0])
inner = [pr for pr in pairs if abs(Pl[pr[0]][0]) < XC]
left = [pr for pr in pairs if Pl[pr[0]][0] <= -XC][-1:]
right = [pr for pr in pairs if Pl[pr[0]][0] >= XC][:1]
chain = left + inner + right
print('chain', len(chain), 'x range', Pl[chain[0][0]][0], Pl[chain[-1][0]][0])

# ---------------------------------------------------------------------------------------------- mouth bag
img = Image.open(io.BytesIO(B[j['bufferViews'][j['images'][j['textures'][j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]['bufferView']]['byteOffset']:][:j['bufferViews'][j['images'][j['textures'][j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]['bufferView']]['byteLength']])).convert('RGB')
A = np.asarray(img).astype(np.float32)
def patch_uv(rgb, size=5):
    """UV of the flattest size x size atlas patch closest to rgb (so the bag takes colour from the existing material)."""
    H, Wd, _ = A.shape
    s = size
    c = np.cumsum(np.cumsum(np.pad(A, ((1, 0), (1, 0), (0, 0))), 0), 1)
    mean = (c[s:, s:] - c[:-s, s:] - c[s:, :-s] + c[:-s, :-s]) / (s * s)
    c2 = np.cumsum(np.cumsum(np.pad(A * A, ((1, 0), (1, 0), (0, 0))), 0), 1)
    m2 = (c2[s:, s:] - c2[:-s, s:] - c2[s:, :-s] + c2[:-s, :-s]) / (s * s)
    var = (m2 - mean * mean).sum(2)
    cost = ((mean - np.array(rgb)) ** 2).sum(2) + var * 0.15
    y, x = np.unravel_index(np.argmin(cost[::2, ::2]), cost[::2, ::2].shape)
    y *= 2; x *= 2
    return ((x + s / 2) / Wd, (y + s / 2) / H), mean[y, x]
UV_TEETH, c1 = patch_uv((238, 226, 204)); UV_DARK, c2 = patch_uv((58, 20, 24)); UV_TONGUE, c3 = patch_uv((205, 105, 112))
print('bag colours teeth/dark/tongue', c1.round(), c2.round(), c3.round())

bag_tris = []
def addv(p, n, uv, jw, side_=0):
    Pl.append(tuple(p)); Nl.append(tuple(n)); UVl.append(tuple(uv)); Jl.append(tuple(jw[0])); Wl.append(tuple(jw[1])); side.append(side_)
    return len(Pl) - 1
BAGW = {}      # vertex index -> {bone: weight} overrides (filled below, names resolved after bones are known)
bagw = {}
cx = np.array([Pl[pr[0]][0] for pr in chain])
ys = np.array([Pl[pr[0]][1] for pr in chain]); zs = np.array([Pl[pr[0]][2] for pr in chain])
nch = len(chain)
TOOTH = 0.007
def strip(rowA, rowB, flip=False):
    for i in range(nch - 1):
        a, b, c, d = rowA[i], rowA[i + 1], rowB[i + 1], rowB[i]
        if flip: bag_tris.extend([(a, c, b), (a, d, c)])
        else: bag_tris.extend([(a, b, c), (a, c, d)])
zero = ([0, 0, 0, 0], [1, 0, 0, 0])
def row(kind, offs, uv, nrm):
    r = []
    for i, pr in enumerate(chain):
        base = np.array(Pl[pr[0]])
        w = 1.0 - min(1.0, abs(base[0]) / XC) ** 2          # taper toward the corners
        p = base + np.array([offs[0] * (1 - 0.35 * (1 - w)) - base[0] * offs[3], offs[1] * w, offs[2]])
        v = addv(p, nrm, uv, zero)
        bagw[v] = kind
        r.append(v)
    return r
# upper wall: lip row -> teeth row -> back; lower wall likewise
Tt0 = [pr[0] for pr in chain]; Bt0 = [pr[1] for pr in chain]
Tt1 = row('up', (0, 0.0, -0.004, 0.0), UV_DARK, (0, -1, 0.1))
Bt1 = row('lo', (0, 0.0, -0.004, 0.0), UV_DARK, (0, 1, 0.1))
# teeth bands are vertical: the top wall teeth hang down a little, the bottom ones stand up a little
Tt1b = row('up', (0, -0.007, -0.009, 0.0), UV_TEETH, (0, 0, 1))
Bt1b = row('lo', (0, 0.007, -0.009, 0.0), UV_TEETH, (0, 0, 1))
Tk = row('up', (0, 0.004, -0.07, 0.25), UV_DARK, (0, -1, 0))
Bk = row('lo', (0, -0.002, -0.07, 0.25), UV_TONGUE, (0, 1, 0))
Bk2 = row('mid', (0, 0.0, -0.10, 0.35), UV_DARK, (0, 0, 1))
Tk2 = Bk2
strip(Tt0, Tt1); strip(Tt1b, Tk); strip(Tt1, Tt1b, True)
strip(Bt0, Bt1, True); strip(Bt1b, Bk, True); strip(Bt1, Bt1b)
strip(Tk, Tk2); strip(Bk, Bk2, True)

# tongue: a flat pink lump on the floor of the mouth
tg = []
tr, ph = 7, 12
for a_ in range(tr + 1):
    for b_ in range(ph):
        th = (a_ / tr) * np.pi / 2; pp = b_ / ph * 2 * np.pi
        p = np.array([0.045 * np.sin(th) * np.cos(pp), 1.345 + 0.012 * np.cos(th), 0.255 + 0.06 * np.sin(th) * np.sin(pp)])
        tg.append(addv(p, (0, 1, 0), UV_TONGUE, zero)); bagw[tg[-1]] = 'lo'
for a_ in range(tr):
    for b_ in range(ph):
        i0 = tg[a_ * ph + b_]; i1 = tg[a_ * ph + (b_ + 1) % ph]; i2 = tg[(a_ + 1) * ph + b_]; i3 = tg[(a_ + 1) * ph + (b_ + 1) % ph]
        bag_tris.extend([(i0, i1, i3), (i0, i3, i2)])

# ---------------------------------------------------------------------------------------------- new bones
Pn = np.array(Pl)
def near_z(x, y, r=0.012):
    m = (np.abs(Pn[:nv0, 0] - x) < r) & (np.abs(Pn[:nv0, 1] - y) < r) & (Pn[:nv0, 2] > 0.2)
    return float(np.median(Pn[:nv0][m, 2])) if m.any() else 0.32
zc = float(zs[0])
BONES = {
    'jaw':          (0.0, 1.37, 0.10),
    'lip_up':       (0.0, 1.372, near_z(0.0, 1.372)),
    'lip_corner.L': (0.092, 1.368, zc), 'lip_corner.R': (-0.092, 1.368, zc),
    'brow.L':       (0.075, 1.512, near_z(0.075, 1.512)), 'brow.R': (-0.075, 1.512, near_z(-0.075, 1.512)),
    'lid.L':        (0.082, 1.466, near_z(0.082, 1.466)), 'lid.R': (-0.082, 1.466, near_z(-0.082, 1.466)),
}
bnames = list(BONES)
bidx = {n: len(jn) + i for i, n in enumerate(bnames)}
print('bones', {k: tuple(round(x, 3) for x in v) for k, v in BONES.items()})

# ---------------------------------------------------------------------------------------------- weights
Pn = np.array(Pl); nv = len(Pn)
x, y, z = Pn[:, 0], Pn[:, 1], Pn[:, 2]
sd = np.array(side)
d = y - f_mouth(x)
lat = 1 - smooth(XC - 0.01, XC + 0.09, np.abs(x))
fade = smooth(1.15, 1.26, y) * smooth(0.02, 0.14, z) * (y < 1.40)
below_far = np.clip(-d / 0.02, 0, 1)
s_in = np.where(d < 0, 1.0, 0.0)
s = s_in * (1 - smooth(XC - 0.02, XC + 0.01, np.abs(x))) + below_far * smooth(XC - 0.02, XC + 0.01, np.abs(x))
wj = lat * s * fade
wj = np.where(sd == +1, 0.0, wj)
wj = np.where(sd == -1, lat * fade, wj)
newbones = {n: np.zeros(nv) for n in bnames}
newbones['jaw'] = wj
def gauss(cx_, cy_, rx, ry, zmin=0.2):
    return np.exp(-(((x - cx_) / rx) ** 2 + ((y - cy_) / ry) ** 2)) * (z > zmin)
for sgn, nm in ((1, 'L'), (-1, 'R')):
    newbones['lip_corner.' + nm] = gauss(sgn * 0.093, 1.368, 0.028, 0.022)
    newbones['brow.' + nm] = gauss(sgn * 0.075, 1.512, 0.055, 0.030)
    newbones['lid.' + nm] = gauss(sgn * 0.082, 1.478, 0.035, 0.012) * (y > 1.468)
newbones['lip_up'] = gauss(0.0, 1.376, 0.05, 0.016) * (d > -0.002)
# the brow gaussian must not tug the eyelid row and vice versa
for nm in 'LR': newbones['brow.' + nm] *= (1 - np.clip(newbones['lid.' + nm] * 1.5, 0, 1))
# bag vertices: explicit
for v, kind in bagw.items():
    for n in bnames: newbones[n][v] = 0
    if kind == 'up':   newbones['jaw'][v] = 0
    elif kind == 'lo': newbones['jaw'][v] = 1
    elif kind == 'mid': newbones['jaw'][v] = 0.5
# only touch real face verts
region = (np.abs(x) < 0.2) & (z > 0.0) & (y > 1.1) & (y < 1.6)
for v in bagw: region[v] = True
for n in bnames: newbones[n] = np.where(region, newbones[n], 0.0)

nvx = [0, 0]
Jn = np.zeros((nv, 4), np.int32); Wn = np.zeros((nv, 4), np.float32)
J0 = np.array(Jl, np.int32); W0 = np.array(Wl, np.float32)
for v in range(nv):
    tot = {}
    rem = 1.0
    for n in ('lip_corner.L', 'lip_corner.R', 'lid.L', 'lid.R', 'brow.L', 'brow.R', 'lip_up', 'jaw'):
        w = float(min(newbones[n][v], 1.0)) * rem
        if w > 0.01: tot[bidx[n]] = w; rem -= w
    if v in bagw: rem = 0.0
    if rem > 0.001:
        for k in range(4):
            if W0[v, k] > 0: tot[int(J0[v, k])] = tot.get(int(J0[v, k]), 0) + float(W0[v, k]) * rem
    items = sorted(tot.items(), key=lambda kv: -kv[1])[:4]
    sm = sum(w for _, w in items) or 1.0
    for k, (b, w) in enumerate(items): Jn[v, k] = b; Wn[v, k] = w / sm
    if not items: Jn[v, 0] = head_i; Wn[v, 0] = 1.0

# ---------------------------------------------------------------------------------------------- write
all_tris = np.array(out_tris + bag_tris, dtype=np.uint32)
Nn = np.array(Nl, np.float32)
def setacc(i, arr, ctype):
    arr = np.ascontiguousarray(arr.astype(CT[ctype][0]))
    a = j['accessors'][i]; a['count'] = len(arr)
    a.pop('min', None); a.pop('max', None)
    return arr.tobytes()
repl = {}
def put(attr_acc, arr, ctype, minmax=False):
    a = j['accessors'][attr_acc]
    data = setacc(attr_acc, arr, ctype)
    if minmax: a['min'] = [float(v) for v in arr.min(0)]; a['max'] = [float(v) for v in arr.max(0)]
    repl[a['bufferView']] = data
put(at['POSITION'], Pn.astype(np.float32), 5126, True)
put(at['NORMAL'], Nn, 5126)
put(at['TEXCOORD_0'], np.array(UVl, np.float32), 5126)
put(at['JOINTS_0'], Jn.astype(np.uint8), 5121)
put(at['WEIGHTS_0'], Wn, 5126)
put(prim['indices'], all_tris.reshape(-1), 5125)

# bones: nodes under head, identity rotation, offset so the bind pose equals head's bind frame translated
iH = ibm[head_i]; Hb = np.linalg.inv(iH)
newibm = []
head_node = j['nodes'][sk['joints'][head_i]]
for n in bnames:
    pw = np.array(BONES[n] + (1.0,))
    t = (iH @ pw)[:3]                         # position in head bind frame
    j['nodes'].append({'name': n, 'translation': [float(v) for v in t]})
    head_node.setdefault('children', []).append(len(j['nodes']) - 1)
    sk['joints'].append(len(j['nodes']) - 1)
    T = np.eye(4); T[:3, 3] = -t
    newibm.append(T @ iH)
allibm = np.concatenate([ibm, np.array(newibm)])
a = j['accessors'][sk['inverseBindMatrices']]; a['count'] = len(allibm)
repl[a['bufferView']] = np.ascontiguousarray(allibm.transpose(0, 2, 1).astype('<f4')).tobytes()

out = bytearray()
for k, bv in enumerate(j['bufferViews']):
    data = repl[k] if k in repl else B[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]
    while len(out) % 4: out.append(0)
    bv['byteOffset'] = len(out); bv['byteLength'] = len(data); out += data
j['buffers'][0]['byteLength'] = len(out)
while len(out) % 4: out.append(0)
js = json.dumps(j, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
glb = struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(out)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(out), 0x004E4942) + bytes(out)
open(DST, 'wb').write(glb)
print('wrote', DST, len(glb), 'verts', nv, 'tris', len(all_tris))
