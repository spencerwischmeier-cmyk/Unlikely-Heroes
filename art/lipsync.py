#!/usr/bin/env python3
"""Mouth-shape timing for voice lines (Rhubarb Lip Sync + a loudness envelope) -> godot/audio/voice/lipsync/<id>.json

  python3 art/lipsync.py                      # every line spoken by vesk, grudd and the other humanoids (not dodger/narrator)
  python3 art/lipsync.py intro_04 intro_06    # just these ids
  python3 art/lipsync.py --speaker vesk       # one speaker (repeatable); --all = every speaker; --force re-does existing files

Needs: rhubarb (env RHUBARB, or `rhubarb` on PATH, or /opt/rhubarb/rhubarb; release zip from
github.com/DanielSWolf/rhubarb-lip-sync), ffmpeg, numpy. The delivery tags [like this] are stripped from the dialog text
passed to Rhubarb (better timing than pure phonetic mode). Output per line:
  {"duration": s, "cues": [[start, end, "A".."H"|"X"], ...], "env_fps": 50, "env": [0..100 ...], "stress": [t, ...]}
env is the loudness envelope (95th percentile = 100) used to scale mouth opening; stress lists the loud syllable peaks
(brow raises / head nods).
"""
import json, os, re, shutil, subprocess, sys, tempfile
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
VOICE = os.path.normpath(os.path.join(HERE, '../godot/audio/voice'))
OUT = os.path.join(VOICE, 'lipsync')
SKIP = {'dodger', 'narrator', 'loudspeaker', 'speaker'}
FPS = 50

def rhubarb_bin():
    for c in (os.environ.get('RHUBARB'), shutil.which('rhubarb'), '/opt/rhubarb/rhubarb', '/tmp/face_dl/rh/Rhubarb-Lip-Sync-1.14.0-Linux/rhubarb'):
        if c and os.path.exists(c): return c
    sys.exit('rhubarb not found: set RHUBARB=/path/to/rhubarb')

def script_lines():
    d = json.load(open(os.path.join(VOICE, 'script.json')))
    out = {}
    for k, v in d.items():
        if k.startswith('_'): continue
        if isinstance(v, list):
            for r in v: out[r[0]] = (r[1], r[2])
        else:
            for kk, arr in v.items():
                for i, t in enumerate(arr): out['%s_%s_%d' % (k, kk, i + 1)] = (k, t)
    return out

def envelope(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', '16000', '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32)
    hop = 16000 // FPS
    n = len(x) // hop
    if n == 0: return [], []
    rms = np.sqrt((x[:n * hop].reshape(n, hop) ** 2).mean(1))
    db = 20 * np.log10(rms + 1e-5)
    e = np.clip((db + 50) / 40, 0, 1)                      # -50..-10 dB -> 0..1
    ref = max(np.percentile(e[e > 0.05], 95), 0.2) if (e > 0.05).any() else 1.0
    e = np.clip(e / ref, 0, 1.2)
    sm = np.convolve(e, np.hanning(7) / np.hanning(7).sum(), 'same')
    # stressed syllables: local maxima well above the line's median level, at least 0.3 s apart
    med = np.median(sm[sm > 0.15]) if (sm > 0.15).any() else 0.5
    stress, last = [], -9.0
    for i in range(2, n - 2):
        if sm[i] >= sm[i - 1] and sm[i] > sm[i + 1] and sm[i] > max(0.78, med * 1.25) and i / FPS - last > 0.3:
            stress.append(round(i / FPS, 2)); last = i / FPS
    return [int(round(v * 100)) for v in np.clip(e, 0, 1)], stress

def do(id_, text, rh):
    src = os.path.join(VOICE, id_ + '.ogg')
    if not os.path.exists(src): return False
    args = [rh, '-f', 'json', '-q', '--extendedShapes', 'GHX', src]
    clean = re.sub(r'\[[^\]]*\]', ' ', text or '').replace('...', ' ').strip()
    tf = None
    if re.search(r'[A-Za-z]', clean):
        tf = tempfile.NamedTemporaryFile('w', suffix='.txt', delete=False); tf.write(clean); tf.close()
        args += ['-d', tf.name]
    r = subprocess.run(args, capture_output=True, text=True)
    if tf: os.unlink(tf.name)
    if r.returncode != 0 and tf:                          # text mode failed (odd words): fall back to phonetic
        r = subprocess.run([rh, '-f', 'json', '-q', '--extendedShapes', 'GHX', src], capture_output=True, text=True)
    if r.returncode != 0:
        print('FAIL', id_, r.stderr[-200:]); return False
    j = json.loads(r.stdout)
    env, stress = envelope(src)
    o = {'duration': j['metadata']['duration'], 'cues': [[c['start'], c['end'], c['value']] for c in j['mouthCues']],
         'env_fps': FPS, 'env': env, 'stress': stress}
    os.makedirs(OUT, exist_ok=True)
    json.dump(o, open(os.path.join(OUT, id_ + '.json'), 'w'), separators=(',', ':'))
    return True

if __name__ == '__main__':
    a = sys.argv[1:]
    force = '--force' in a
    speakers = [a[i + 1] for i, v in enumerate(a) if v == '--speaker']
    allsp = '--all' in a
    ids = [v for i, v in enumerate(a) if not v.startswith('--') and (i == 0 or a[i - 1] != '--speaker')]
    lines = script_lines()
    if not ids:
        ids = [k for k, (sp, _) in lines.items() if (sp in speakers if speakers else (allsp or sp not in SKIP))]
    rh = rhubarb_bin(); done = 0
    for i in ids:
        if not force and os.path.exists(os.path.join(OUT, i + '.json')): continue
        if do(i, lines.get(i, ('', ''))[1], rh): done += 1
    print('lipsync: wrote', done, 'of', len(ids))
