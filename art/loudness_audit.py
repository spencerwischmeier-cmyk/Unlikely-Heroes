"""Loudness audit for godot/audio/sfx: integrated LUFS, true-ish peak, length and channels per file, so new
sounds can be levelled to sit with the families they play next to.
   python3 art/loudness_audit.py                  every sfx
   python3 art/loudness_audit.py bot_die chars_   only names starting with these
   python3 art/loudness_audit.py --groups         one line per family (name without _<n>), averaged
Short one-shots are padded with silence so ffmpeg's ebur128 gate gives a stable figure (same as the generators)."""
import concurrent.futures as cf, json, os, re, subprocess, sys
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'sfx')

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
    files = sorted(f for f in os.listdir(SFX) if f.endswith(('.ogg', '.mp3')) and (not args or f.startswith(tuple(args))))
    with cf.ThreadPoolExecutor(8) as ex:
        res = dict(zip(files, ex.map(lambda f: measure(os.path.join(SFX, f)), files)))
    if groups:
        fam = {}
        for f, r in res.items(): fam.setdefault(re.sub(r'_\d+$', '', os.path.splitext(f)[0]), []).append(r)
        for n, rs in sorted(fam.items()):
            print(f'{n:28s} n={len(rs)}  I={sum(r[0] for r in rs) / len(rs):6.1f} LUFS  peak={max(r[1] for r in rs):5.1f}')
    else:
        for f, (i, tp, d, ch) in res.items(): print(f'{f:32s} I={i:6.1f} LUFS  peak={tp:5.1f}  {d:5.2f}s  ch={ch}')
    vals = [r[0] for r in res.values() if r[0] > -70]
    if vals: print(f'-- {len(vals)} files, median {sorted(vals)[len(vals) // 2]:.1f} LUFS')
