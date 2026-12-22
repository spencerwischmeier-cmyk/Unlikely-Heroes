# music495: rhythm / melody layers of the level 1 panic and fight themes, split from the themes themselves
# (no new music) -> godot/audio/music/stems/<name>_r.ogg (drums + bass) and <name>_m.ogg (the rest).
#   python3 art/music_stems495.py [name...]
# Harmonic/percussive masks (librosa) plus everything under ~150 Hz give the rhythm layer; the melody layer is
# the exact remainder. Each is then brought to UNDER dB below the theme's loudness, so one alone thins the music
# without dropping it out. Both keep the theme's length and loop point: music495.gd plays the three locked together
# and moves the weight between them.
import json, os, subprocess, sys, tempfile
from multiprocessing import Pool
import numpy as np, librosa, soundfile as sf
HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.path.join(HERE, '..', 'godot', 'audio', 'music')
NAMES = ['area_junkyard', 'area_plaza', 'area_terrace', 'area_gardens', 'area_docks', 'area_mast', 'area_yard',
         'combat_a', 'combat_b', 'combat_c']
N, H = 4096, 1024
UNDER = 2.5    # LU
PEAK = 0.89

def lufs(path):
    m = subprocess.run(['ffmpeg', '-nostats', '-i', path, '-af', 'ebur128', '-f', 'null', '-'], capture_output=True, text=True).stderr
    return float([l for l in m.splitlines() if l.strip().startswith('I:')][-1].split()[1])

def split(name):
    y, sr = sf.read(f'{DIR}/{name}.ogg', always_2d=True)
    y = y.T.astype(np.float32)
    n = y.shape[1]
    loop = int(json.load(open(f'{DIR}/loops.json'))[name] * sr)
    # run on past the end into the loop point, so the masks (and the seam) see what is really heard next
    x = np.concatenate([y, y[:, loop:loop + 3 * sr]], axis=1)
    S = np.stack([librosa.stft(c, n_fft=N, hop_length=H) for c in x])
    _, perc = librosa.decompose.hpss(np.abs(S).mean(axis=0), kernel_size=(17, 31), mask=True, power=2.0)
    hz = librosa.fft_frequencies(sr=sr, n_fft=N)
    low = np.clip((220.0 - hz) / 100.0, 0.0, 1.0)[:, None]      # all of it under 120 Hz, none over 220
    mask = low + (1.0 - low) * perc
    r = np.stack([librosa.istft(s * mask, hop_length=H, n_fft=N, length=x.shape[1]) for s in S])[:, :n]
    os.makedirs(f'{DIR}/stems', exist_ok=True)
    want, out = lufs(f'{DIR}/{name}.ogg') - UNDER, []
    for tag, a in (('r', r), ('m', y - r)):
        with tempfile.NamedTemporaryFile(suffix='.wav') as t:
            sf.write(t.name, a.T, sr, subtype='FLOAT')
            have = lufs(t.name)
            gain = min(want - have, 20 * np.log10(PEAK / np.abs(a).max()))
            sf.write(t.name, a.T * 10 ** (gain / 20), sr, subtype='FLOAT')
            subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', t.name, '-c:a', 'libvorbis', '-q:a', '4',
                            f'{DIR}/stems/{name}_{tag}.ogg'], check=True)
        out.append(f'{tag} {have:.1f} {gain:+.1f} = {have + gain:.1f} LUFS')
    chk = [sf.info(f'{DIR}/stems/{name}_{t}.ogg').frames - n for t in 'rm']
    return f'{name}: theme {want + UNDER:.1f} LUFS, {", ".join(out)}, length off by {chk} samples'

if __name__ == '__main__':
    with Pool(2) as p:
        for s in p.imap(split, sys.argv[1:] or NAMES): print(s, flush=True)
