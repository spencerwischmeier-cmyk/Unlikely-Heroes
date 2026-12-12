#!/usr/bin/env python3
"""phys303: rewrite a COPY of the godot project so every physics query is counted by the line that made it.
usage: phys303_instrument.py <copy of godot dir>   (never run it on the real tree)"""
import re, sys, pathlib
root = pathlib.Path(sys.argv[1])
recv = r'(?<![\w)\].])((?:\([^()]*\)|[A-Za-z_]\w*(?:\([^()]*\))?)(?:\.[A-Za-z_]\w*(?:\([^()]*\))?)*)\.direct_space_state\b'
n = 0
for p in (root / 'scripts').rglob('*.gd'):
    if 'phys303_q.gd' in p.name: continue
    src = p.read_text()
    if 'direct_space_state' not in src and 'space_get_direct_state' not in src: continue
    out = []
    for i, line in enumerate(src.split('\n'), 1):
        if 'direct_space_state' in line:
            tag = f'{p.name}:{i}'
            line, k = re.subn(recv, lambda m: f'preload("res://scripts/level/phys303/phys303_q.gd").w({m.group(1)}.direct_space_state, "{tag}")', line)
            n += k
        if 'space_get_direct_state(' in line and 'phys303' not in line:
            tag = f'{p.name}:{i}'
            line, k = re.subn(r'PhysicsServer3D\.space_get_direct_state\(([^()]*)\)', lambda m: f'preload("res://scripts/level/phys303/phys303_q.gd").w(PhysicsServer3D.space_get_direct_state({m.group(1)}), "{tag}")', line)
            n += k
        line = re.sub(r':\s*PhysicsDirectSpaceState3D\b', '', line)
        line = re.sub(r'->\s*PhysicsDirectSpaceState3D\b', '', line)
        line = re.sub(r'\bas PhysicsDirectSpaceState3D\b', '', line)
        out.append(line)
    txt = '\n'.join(out)
    if 'phys303_q.gd").w(' in txt:
        txt = re.sub(r'(\bvar\s+\w+\s*):=', r'\1=', txt)     # the meter is untyped: no inferred types in these files
    p.write_text(txt)
print('wrapped', n)
