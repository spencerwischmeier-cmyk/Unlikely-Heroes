"""sound497: the TRIM table in scripts/level/sound497/sound497.gd. Every file this pass adds or re-cuts is brought to its group's
A-weighted level (first second), on top of vesksnd401's own file and floor trims. Run from godot/: python3 tools/sound497_trims.py"""
import subprocess, re, glob, os, numpy as np
SFX = 'audio/sfx/'
TARGET = {'step_stone': 8.5, 'step_grass': 14.5, 'step_wood': 11.0, 'step_gravel': 15.0, 'jump': 19.5, 'grind_start': 21.0, 'land': 11.4,
          'land_heavy': 19.0, 'dash': 18.7, 'dash_whoosh': 19.0, 'hook_fire': 18.5, 'hook_latch': 12.4, 'double_jump': 22.0, 'jet_ignite': 18.5, 'rope_swing': 21.0,
          's497_grab': 13.0, 's497_unhook': 12.0, 's497_railoff': 13.0}
f = np.arange(22051.).clip(1); f2 = f * f
W = (12194**2 * f2 * f2 / ((f2 + 20.6**2) * np.sqrt((f2 + 107.7**2) * (f2 + 737.9**2)) * (f2 + 12194**2)))**2 * 10**.2
def lev(p):
    x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-f', 'f32le', '-ac', '1', '-ar', '44100', '-'], capture_output=True).stdout, np.float32)[:44100]
    X = np.abs(np.fft.rfft(x, 44100)).astype(float)**2
    return 10 * np.log10((X * W).sum() / 1e5 + 1e-12), 10 * np.log10(X.sum() / 1e5 + 1e-12)
src = open('scripts/level/vesksnd401/vesksnd401.gd').read()
FILE = {k: float(v) for k, v in re.findall(r'"(\w+)": (-?[\d.]+)', src[src.index('const FILE'):src.index('const SURF')])}
SURF = {k: float(v) for k, v in re.findall(r'"(\w+)": (-?[\d.]+)', src[src.index('const SURF'):src.index('## Snd.play: a floor')])}
SURF['step_concrete'] += 5; SURF['step_tile'] += 3.5
out = {}
new = [os.path.basename(p)[:-4] for g in ['land_[123]', 'land_heavy_?', 'dash_[12]', 'dash_whoosh_?', 'hook_fire_?', 'hook_latch_?', 'grind_start_?', 'step_grass_[456]', 'double_jump_?', 'jet_ignite_?', 'rope_swing_?', 's497_*'] for p in sorted(glob.glob(SFX + g + '.ogg'))]
for n in new:
    own = re.match(r's497_(step_\w+|jump_1|grind_start)$', n)
    key = own.group(1) if own else n                              # a re-cut file is played under the old file's name
    g = re.sub(r'_\d+$', '', key)
    a, z = lev(f'{SFX}{n}.ogg')
    out[key] = round(float(np.clip(TARGET[g] - a - FILE.get(key, 0) - SURF.get(g, 0), -6, 7)), 1)
    print(f'# {n:22s} A {a:5.1f} flat {z:5.1f} -> trim {out[key]:5.1f}: A {a + out[key] + FILE.get(key, 0) + SURF.get(g, 0):5.1f} flat {z + out[key] + FILE.get(key, 0) + SURF.get(g, 0):5.1f}')
print('const TRIM := {' + ', '.join(f'"{k}": {v}' for k, v in out.items()) + '}')
