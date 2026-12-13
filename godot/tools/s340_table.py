#!/usr/bin/env python3
"""seams340: pops and flashes per transition, before vs after.
usage: s340_table.py <before dir> <after dir>   (each holds <run>.gl.json from s340_scan.py --json)
Each glitch goes to the transition of the event it sits next to (within 2.5 s); 'between' = no transition near.
Pops = acut (a sound cut dead), cut (a 24 dB drop in 4 ms in the mix), click, music, voice.
Flashes = flash, snap, cam, hud, mouse."""
import sys, json, os, collections
POPS = {'acut', 'cut', 'click', 'music', 'voice'}
CLS = [('drive_new_game', 'title to game'), ('drive_knockout', 'knockout and respawn'), ('drive_resume', 'pause open/close'), ('drive_continue', 'Continue'), ('drive_quit', 'quit to title'), ('menu:title', 'quit to title'),
       ('downed', 'knockout and respawn'), ('respawned', 'knockout and respawn'), ('boss_down', 'boss/chief down'),
       ('cut_in', 'cutscene in'), ('cut_out', 'cutscene out'), ('pause', 'pause open/close'), ('drive_pause', 'pause open/close'),
       ('shop', 'Gizmart open/close'), ('drive_shop', 'Gizmart open/close'), ('music', 'music change'),
       ('zone:sp_', 'setpiece/lift start'), ('zone:yard_gate', 'setpiece/lift start'), ('ride', 'ride start'), ('zone', 'zone arrival'),
       ('boss', 'boss intro card'), ('level_end', 'level end'), ('level_complete', 'level end'), ('menu', 'menu change')]
def cls(near):
    for k, v in CLS:
        if near.startswith(k): return v
    return 'between transitions' if near == 'none' else near.split(':')[0]
def load(d):
    t = collections.defaultdict(lambda: [0, 0])
    for f in sorted(os.listdir(d)):
        if not f.endswith('.gl.json'): continue
        for g in json.load(open(os.path.join(d, f))):
            t[cls(g['near'])][0 if g['kind'] in POPS else 1] += 1
    return t
b, a = load(sys.argv[1]), load(sys.argv[2])
print('| transition | pops before | pops after | flashes before | flashes after |\n|---|---|---|---|---|')
tot = [0, 0, 0, 0]
for k in sorted(set(b) | set(a), key=lambda k: -(b[k][0] + b[k][1])):
    r = [b[k][0], a[k][0], b[k][1], a[k][1]]; tot = [x + y for x, y in zip(tot, r)]
    print(f'| {k} | ' + ' | '.join(map(str, r)) + ' |')
print('| **all** | ' + ' | '.join(f'**{x}**' for x in tot) + ' |')
