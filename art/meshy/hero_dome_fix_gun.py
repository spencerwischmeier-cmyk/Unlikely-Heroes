"""Puts the dome hero's `gun` bone in his palm. Meshy's hand bone has a very long tail, so the
gun bone build_hero_dome.py placed at 0.6 of it landed ~22 m out. This sets the bone's rest to GUN_T
(hand-local, armature units = cm) and drops its animation channels so every clip keeps that rest.
  python3 art/meshy/hero_dome_fix_gun.py godot/models/hero_dome.glb godot/models/hero_dome_cs_anims.glb"""
import json, struct, sys
GUN_T = [0.0, 10.0, 0.0]

def fix(path):
    b = open(path, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + n]); rest = b[20 + n:]
    gi = [i for i, nd in enumerate(j['nodes']) if nd.get('name') == 'gun']
    for i in gi:
        j['nodes'][i]['translation'] = GUN_T; j['nodes'][i]['rotation'] = [0, 0, 0, 1]; j['nodes'][i].pop('scale', None)
    dropped = 0
    for a in j.get('animations', []):
        keep = [c for c in a['channels'] if c['target'].get('node') not in gi]
        dropped += len(a['channels']) - len(keep); a['channels'] = keep
    js = json.dumps(j, separators=(',', ':')).encode()
    js += b' ' * (-len(js) % 4)
    out = b'glTF' + struct.pack('<II', 2, 12 + 8 + len(js) + len(rest)) + struct.pack('<I', len(js)) + b'JSON' + js + rest
    open(path, 'wb').write(out)
    print(path, 'gun nodes', gi, 'dropped channels', dropped)

for p in sys.argv[1:]: fix(p)
