"""Re-skins the dome hero's twin turbine jetpack to the chest. Meshy's auto-rig weighted the turbine pods
(and their fins) to the upper arms, so every arm swing dragged and tore the jetpack across his body.
Arm-weighted vertices above Y_FULL (or behind the back plate) go 100% to `chest`; between Y_BLEND and Y_FULL they are blended.
  python3 art/meshy/hero_dome_fix_weights.py godot/models/hero_dome.glb"""
import json, struct, sys
import numpy as np
Y_BLEND, Y_FULL = 1.20, 1.28
ARM = ['mixamorig:LeftShoulder', 'mixamorig:LeftArm', 'mixamorig:LeftForeArm',
       'mixamorig:RightShoulder', 'mixamorig:RightArm', 'mixamorig:RightForeArm']

path = sys.argv[1]
b = bytearray(open(path, 'rb').read())
n = struct.unpack('<I', b[12:16])[0]
j = json.loads(bytes(b[20:20 + n])); B0 = 20 + n + 8
names = [j['nodes'][i]['name'] for i in j['skins'][0]['joints']]
chest = names.index('chest'); arm_ids = [names.index(a) for a in ARM]

def view(i):
    a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    assert 'byteStride' not in bv
    ct = {5126: np.float32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]; nc = {'VEC3': 3, 'VEC4': 4}[a['type']]
    off = B0 + bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    return np.frombuffer(b, dtype=ct, count=a['count'] * nc, offset=off).reshape(a['count'], nc), off

for m in j['meshes']:
    for prim in m['primitives']:
        at = prim['attributes']
        P, _ = view(at['POSITION']); J, jo = view(at['JOINTS_0']); W, wo = view(at['WEIGHTS_0'])
        J = J.copy(); W = W.copy()
        arm_w = sum(W[:, k] * np.isin(J[:, k], arm_ids) for k in range(4))
        f = np.clip((P[:, 1] - Y_BLEND) / (Y_FULL - Y_BLEND), 0, 1)
        f = np.maximum(f, np.clip((-0.16 - P[:, 2]) / 0.08, 0, 1) * (P[:, 1] > 0.95))   # the nozzle ends hang low behind the back
        f = f * (arm_w > 0.05)
        sel = f > 0
        # move the arm share of these vertices onto the chest
        for v in np.nonzero(sel)[0]:
            w = {}
            for k in range(4):
                jj = int(J[v, k]); ww = float(W[v, k])
                if ww <= 0: continue
                if jj in arm_ids:
                    w[chest] = w.get(chest, 0) + ww * f[v]; ww *= 1 - f[v]
                w[jj] = w.get(jj, 0) + ww
            top = sorted(w.items(), key=lambda kv: -kv[1])[:4]
            s = sum(x for _, x in top)
            J[v] = [t[0] for t in top] + [0] * (4 - len(top)); W[v] = [t[1] / s for t in top] + [0] * (4 - len(top))
        b[jo:jo + J.nbytes] = J.tobytes(); b[wo:wo + W.nbytes] = W.tobytes()
        print(m['name'], 'reskinned', int(sel.sum()), 'of', len(P), 'vertices')
open(path, 'wb').write(b)
