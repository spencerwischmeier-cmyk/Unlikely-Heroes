# Per-line loudness envelopes (30 Hz, 0..255, normalised per line) for the acting layer (scripts/cutscene/acting.gd).
# Usage: python3 voice_env.py <godot/audio/voice> <out.json>
#   dome-suit hero: python3 voice_env.py godot/audio/voice_pilot godot/audio/voice_env_pilot.json     (needs ffmpeg + numpy)
import sys, os, json, base64, subprocess
import numpy as np
src, out = sys.argv[1], sys.argv[2]
env = {}
for f in sorted(os.listdir(src)):
    if not f.endswith('.ogg'): continue
    raw = subprocess.run(['ffmpeg', '-v', 'quiet', '-i', os.path.join(src, f), '-ac', '1', '-ar', '8000', '-f', 's16le', '-'], capture_output=True).stdout
    a = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    if len(a) < 800: continue
    n = len(a) // 267
    r = np.sqrt((a[:n * 267].reshape(n, 267) ** 2).mean(axis=1))
    r = r / max(float(np.percentile(r, 97)), 1e-4)
    env[f[:-4]] = base64.b64encode(bytes(np.clip(r * 200, 0, 255).astype(np.uint8))).decode()
json.dump(env, open(out, 'w'), separators=(',', ':'))
print(len(env), os.path.getsize(out))
