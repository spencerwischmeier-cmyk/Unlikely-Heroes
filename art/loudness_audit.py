"""Loudness audit for godot/audio/sfx: integrated LUFS, true-ish peak, length and channels per file, so new
sounds can be levelled to sit with the families they play next to.
   python3 art/loudness_audit.py                  every sfx
   python3 art/loudness_audit.py bot_die chars_   only names starting with these
   python3 art/loudness_audit.py --groups         one line per family (name without _<n>), averaged
   python3 art/loudness_audit.py --voice          the same for godot/audio/voice (cast lines), with each file's
                                                  speaker from script.json and the median per speaker
   python3 art/loudness_audit.py --voice --fix    also re-level the Dodger/Vesk lines more than FIX_DB off their
                                                  speaker's level (TARGET) to it, peaks held under -1.3 dBFS by a
                                                  soft limiter (mono, vorbis q5, like the generators)
Short one-shots are padded with silence so ffmpeg's ebur128 gate gives a stable figure (same as the generators)."""
import concurrent.futures as cf, json, os, re, subprocess, sys
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'sfx')
VOICE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'voice')

def speakers():
    """voice id -> speaker, from audio/voice/script.json (list rows and the per-speaker kind blocks)"""
    d = json.load(open(os.path.join(VOICE, 'script.json'), encoding='utf-8'))
    sp = {}
    for k, v in d.items():
        if k.startswith('_'): continue
        if isinstance(v, list):
            for r in v: sp[r[0]] = r[1]
        else:
            for kk, arr in v.items():
                for j in range(len(arr)): sp[f'{k}_{kk}_{j + 1}'] = k
    # the junkyard discovery chatter keeps its text in level/areas/junkyard.gd
    gd = open(os.path.join(VOICE, '..', '..', 'scripts', 'level', 'areas', 'junkyard.gd'), encoding='utf-8').read()
    for lid, who in re.findall(r'\["(junkyard_[a-z]+_\d+)", "([a-z]+)"', gd): sp[lid] = who
    return sp

# where the cast's lines sit (the generators: Dodger's barks -17, Vesk's story lines -18.8; medians -17.4 / -18.5)
TARGET = {'dodger': -17.3, 'vesk': -18.6}
FIX_DB = 1.8
QUIET = {'junkyard_lookout_2': -19.5}   # a whisper: a little under the rest, not 7 dB under

def relevel(path, li, target):
    """gain to `target` LUFS, peaks soft-limited to -1.3 dBFS; returns the new integrated level"""
    tmp = path + '.lvl.ogg'
    gain = target - li
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', path, '-af',
                    f'volume={gain:.2f}dB,alimiter=limit=0.86:attack=3:release=60:level=disabled',
                    '-ac', '1', '-c:a', 'libvorbis', '-q:a', '5', tmp], check=True)
    os.replace(tmp, path)
    return measure(path)[0]

def measure(path):
    st = subprocess.run(['ffmpeg', '-i', path, '-af', 'apad=pad_dur=0.5,loudnorm=print_format=json', '-f', 'null', '-'],
                        capture_output=True, text=True).stderr
    j = json.loads(st[st.rindex('{'):st.rindex('}') + 1])
    pr = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration:stream=channels', '-of', 'json', path],
                        capture_output=True, text=True).stdout
    p = json.loads(pr)
    return float(j['input_i']), float(j['input_tp']), float(p['format']['duration']), p['streams'][0]['channels']

if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    groups = '--groups' in sys.argv
    if '--voice' in sys.argv: SFX = VOICE
    files = sorted(f for f in os.listdir(SFX) if f.endswith(('.ogg', '.mp3')) and (not args or f.startswith(tuple(args))))
    with cf.ThreadPoolExecutor(8) as ex:
        res = dict(zip(files, ex.map(lambda f: measure(os.path.join(SFX, f)), files)))
    if '--voice' in sys.argv:
        sp = speakers(); by = {}
        for f, (i, tp, d, ch) in res.items():
            who = sp.get(os.path.splitext(f)[0], '?')
            by.setdefault(who, []).append(i)
            if not groups: print(f'{f:32s} {who:10s} I={i:6.1f} LUFS  peak={tp:5.1f}  {d:5.2f}s  ch={ch}')
        for who, v in sorted(by.items()):
            v = sorted(v); print(f'== {who:12s} n={len(v):3d}  median {v[len(v) // 2]:6.1f}  range {v[0]:6.1f} .. {v[-1]:6.1f}')
        if '--fix' in sys.argv:
            todo = []
            for f, r in res.items():
                lid = os.path.splitext(f)[0]; who = sp.get(lid, '?')
                if who not in TARGET or not f.endswith('.ogg'): continue
                t = QUIET.get(lid, TARGET[who])
                if abs(r[0] - t) > FIX_DB: todo.append((f, r[0], t))
            with cf.ThreadPoolExecutor(8) as ex:
                outs = list(ex.map(lambda x: relevel(os.path.join(SFX, x[0]), x[1], x[2]), todo))
            for (f, li, t), lo in zip(todo, outs): print(f'fixed {f:30s} {li:6.1f} -> {lo:6.1f} (target {t})')
            print(f'-- re-levelled {len(todo)} files')
    elif groups:
        fam = {}
        for f, r in res.items(): fam.setdefault(re.sub(r'_\d+$', '', os.path.splitext(f)[0]), []).append(r)
        for n, rs in sorted(fam.items()):
            print(f'{n:28s} n={len(rs)}  I={sum(r[0] for r in rs) / len(rs):6.1f} LUFS  peak={max(r[1] for r in rs):5.1f}')
    else:
        for f, (i, tp, d, ch) in res.items(): print(f'{f:32s} I={i:6.1f} LUFS  peak={tp:5.1f}  {d:5.2f}s  ch={ch}')
    vals = [r[0] for r in res.values() if r[0] > -70]
    if vals: print(f'-- {len(vals)} files, median {sorted(vals)[len(vals) // 2]:.1f} LUFS')
