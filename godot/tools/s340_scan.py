#!/usr/bin/env python3
"""seams340 scanner: reads a recorder run (<tag>.jsonl + <tag>.wav from --seams340-log) and lists the glitches it
finds, each put on the nearest transition event (within WIN s before / after it).

Frame side (from the per-frame rows):
  flash     a full-screen cover (fade / dim ColorRect) whose alpha jumps by > 0.4 for 1-2 frames and comes back:
            a one-frame black or white flash, or one frame of the scene showing through a held black
  snap      a cover going 0 -> >= 0.9 (or back) in one frame with no fade (a hard cut to / from black)
  cam       the active camera changes and changes back within 3 frames, or jumps > 3 m and back within 3 frames,
            or a camera switch while the screen is not covered (alpha < 0.9) that is not a cutscene cut
  hud       a HUD panel shown (or hidden) for only 1-2 frames; the HUD root alpha blinking the same way
  mouse     the mouse mode flipping and flipping back within 3 frames
  music     a music player stopped while still loud (> -30 dB: cut without a fade), a level jump > 12 dB in one
            frame while loud, or a stream jumping back to its start while it plays (restart)
  voice     the same voice line jumping back to its start (a line restarting)
Sound players (recorder events):
  acut      a sound player stopped, freed or given another stream before its end while it was audible
            (estimated > -30 dB with bus volume and 3D distance)
Audio side (Master bus recording):
  click     a sample step > 0.12, > 8x the typical step in the 5 ms around it, into silence (< -40 dBFS for 3 ms
            after): the whole mix cut dead (attacks into sound are by design; noise steps are not counted)
  cut       the 2 ms level dropping >= 24 dB from >= -30 dBFS within 4 ms (a loud sound cut dead)
Usage: s340_scan.py <tag-prefix> [--quiet] [--json out]
"""
import os, re, subprocess
import sys, json, wave, re
import numpy as np

WIN = 2.5

def load_rows(p):
    rows, evs = [], []
    for l in open(p):
        try: d = json.loads(l)
        except ValueError: continue   # (a partial last line of a running log)
        (evs if 'ev' in d else rows).append(d)
    return rows, evs

HANDED = set()
def frame_glitches(rows):
    out = []
    def add(kind, i, what):
        out.append({'kind': kind, 't': rows[i]['t'], 'fr': rows[i]['fr'], 'what': what})
    cova = [max([c[1] for c in r['cov']] + [0.0]) for r in rows]
    for i in range(1, len(rows) - 3):
        a0 = cova[i - 1]
        for n in (1, 2):
            run = cova[i:i + n]; after = cova[i + n]
            if all(abs(x - a0) > 0.4 for x in run) and abs(after - a0) < 0.15 and all((x - a0) * (run[0] - a0) > 0 for x in run):
                names = [c[0] for c in rows[i]['cov']] or [c[0] for c in rows[i - 1]['cov']]
                add('flash', i, f'cover {a0:.2f} -> {run[0]:.2f} for {n} frame(s) ({", ".join(names)[:80]})'); break
        if (a0 < 0.05 and cova[i] >= 0.9) or (a0 >= 0.9 and cova[i] < 0.05):
            names = [c[0] for c in rows[i]['cov']] or [c[0] for c in rows[i - 1]['cov']]
            add('snap', i, f'cover {a0:.2f} -> {cova[i]:.2f} in one frame ({", ".join(names)[:80]})')
    # camera
    for i in range(1, len(rows) - 4):
        c0, c1 = rows[i - 1]['cam'], rows[i]['cam']
        if c1[0] != c0[0]:
            back = any(rows[i + k]['cam'][0] == c0[0] for k in (1, 2, 3))
            if min(cova[i - 1:i + 4]) >= 0.9: continue   # under a full cover (loading screen, knockout black): not seen
            # settle: the new camera's first frames jump > 1.5 m (a stale-position frame on the switch)
            pp = [np.array(_v(rows[i + k]['cam'][2])) for k in range(0, 4)]
            for k in (1, 2, 3):
                if rows[i + k]['cam'][0] == c1[0] and np.linalg.norm(pp[k] - pp[k - 1]) > 1.5 and cova[i + k] < 0.9:
                    add('cam', i + k, f'camera {c1[1]} snapped {np.linalg.norm(pp[k] - pp[k-1]):.1f} m {k} frame(s) after the switch'); break
            if back: add('cam', i, f'camera {c0[1]} -> {c1[1]} and back within 3 frames')
            elif cova[i] < 0.9 and cova[i - 1] < 0.9 and not rows[i]['cut'] and not rows[i - 1]['cut'] \
                    and np.linalg.norm(np.array(_v(c1[2])) - np.array(_v(c0[2]))) > 1.5:   # (a hand-over at the same spot is a blend, not a cut)
                add('cam', i, f'camera switch {c0[1]} -> {c1[1]} with the screen uncovered (cover {cova[i]:.2f})')
        else:
            p0 = np.array(_v(c0[2])); p1 = np.array(_v(c1[2]))
            if np.linalg.norm(p1 - p0) > 3.0 and min(cova[i - 1:i + 4]) < 0.9:
                for k in (1, 2, 3):
                    pk = np.array(_v(rows[i + k]['cam'][2]))
                    if rows[i + k]['cam'][0] == c0[0] and np.linalg.norm(pk - p0) < 1.0:
                        add('cam', i, f'camera {c1[1]} jumped {np.linalg.norm(p1 - p0):.1f} m and back within {k} frame(s)'); break
    # HUD (Reticle334Halo joins the new HUD's group a frame late after a reload while the cross stays drawn: not a blink)
    IGN = ('Reticle334Halo',)
    for i in range(1, len(rows) - 3):
        s0 = set(p for p in rows[i - 1]['hud'][1] if p not in IGN); s1 = set(p for p in rows[i]['hud'][1] if p not in IGN)
        for p in s1 - s0:
            if any(p not in rows[i + k]['hud'][1] for k in (1, 2)) and p not in rows[i + 3]['hud'][1]:
                add('hud', i, f'HUD {p} shown for 1-2 frames')
        for p in s0 - s1:
            if any(p in rows[i + k]['hud'][1] for k in (1, 2)):
                add('hud', i, f'HUD {p} hidden for 1-2 frames')
        h0, h1, h2 = rows[i - 1]['hud'][0], rows[i]['hud'][0], rows[i + 1]['hud'][0]
        if h0 >= 0 and abs(h1 - h0) > 0.5 and abs(h2 - h0) < 0.1:
            add('hud', i, f'HUD alpha {h0:.2f} -> {h1:.2f} for 1 frame')
    # mouse
    for i in range(1, len(rows) - 3):
        if rows[i]['mouse'] != rows[i - 1]['mouse'] and any(rows[i + k]['mouse'] == rows[i - 1]['mouse'] for k in (1, 2)):
            add('mouse', i, f'mouse mode {rows[i-1]["mouse"]} -> {rows[i]["mouse"]} and back')
    # music / voice
    for i in range(1, len(rows)):
        if rows[i]['fr'] in HANDED or rows[i]['fr'] - 1 in HANDED: continue   # (seams340 handed the sound on to a copy)
        m0 = {m[0]: m for m in rows[i - 1]['mus']}; m1 = {m[0]: m for m in rows[i]['mus']}
        for k, m in m0.items():
            if m[3]: continue
            ln = m[4] if len(m) > 4 else 0
            if k not in m1:
                if m[2] > -30.0 and not rows[i]['paused'] and not (ln and m[1] > ln - 0.15): add('music', i, f'{k} stopped at {m[2]:.0f} dB, {m[1]:.1f}/{ln:.1f} s (no fade)')
            else:
                n = m1[k]
                if n[1] + 0.5 < m[1] and n[1] < 0.3 and m[1] > 1.0 and m[2] > -30 and not (ln and m[1] > ln - 0.3): add('music', i, f'{k} restarted from {m[1]:.1f} s')
                if abs(n[2] - m[2]) > 12.0 and min(n[2], m[2]) > -30: add('music', i, f'{k} level jumped {m[2]:.0f} -> {n[2]:.0f} dB in one frame')
        v0, v1 = rows[i - 1]['vo'], rows[i]['vo']
        if v0 and v1 and v0[0] == v1[0] and v1[1] + 0.3 < v0[1] and v1[1] < 0.2:
            add('voice', i, f'voice {v0[0]} restarted from {v0[1]:.1f} s')
    return out

def _v(s):
    if isinstance(s, list): return s
    return [float(x) for x in re.findall(r'-?\d+\.?\d*(?:e-?\d+)?', str(s))[:3]]

def audio_glitches(rawp, rows, sr=44100):
    out = []
    try:
        x = np.fromfile(rawp, dtype=np.float32).reshape(-1, 2).mean(1)
    except Exception:
        return out, 0
    ai = np.array([r['aS'] for r in rows], float); at = np.array([r['t'] for r in rows], float)
    def tm(idx):   # sample index -> frame clock (the frame whose capture brought it in)
        j = np.searchsorted(ai, idx, side='left')
        return float(at[min(j, len(at) - 1)])
    # clicks: a step in a quiet neighbourhood
    d = np.abs(np.diff(x))
    k = int(sr * 0.003)
    sq = np.convolve(x * x, np.ones(k) / k, mode='same')
    rms = np.sqrt(sq[1:])
    cand = np.where((d > 0.12) & (rms < 0.15))[0]
    last = -sr
    w5 = int(sr * 0.005)
    for c in cand:
        if c - last < sr * 0.05: continue
        around = np.concatenate([d[max(0, c - w5):max(0, c - 2)], d[c + 3:c + w5]])
        if len(around) < 10: continue
        med = float(np.median(around))
        if d[c] < 8.0 * max(med, 0.004): continue   # (noise, hiss and crackle step like this all the time: not a click)
        after = x[c + 2:c + 2 + int(sr * 0.003)]
        if len(after) == 0 or np.sqrt((after ** 2).mean()) > 0.01: continue   # (an attack into sound is by design; a step into silence is a cut)
        last = c
        out.append({'kind': 'click', 't': tm(c), 'what': f'step {d[c]:.2f} vs {med:.3f} typical, {20*np.log10(rms[c]+1e-9):.0f} dBFS around'})
    # cuts: 2 ms blocks
    b = int(sr * 0.002); nb = len(x) // b
    lv = 10 * np.log10((x[:nb * b].reshape(nb, b) ** 2).mean(1) + 1e-12)
    last = -999
    for i in range(1, nb - 2):
        if lv[i - 1] >= -30 and min(lv[i], lv[i + 1]) <= lv[i - 1] - 24 and i - last > 25:
            last = i
            out.append({'kind': 'cut', 't': tm(i * b), 'what': f'{lv[i-1]:.0f} -> {min(lv[i], lv[i+1]):.0f} dBFS in 4 ms'})
    return out, len(x) / sr

_FILES = None
_PCM = {}
def _pcm(name):
    """the sound file `name` (found under the project) as mono float32 at 44.1 kHz, via ffmpeg"""
    global _FILES
    if _FILES is None:
        _FILES = {}
        root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
        for d, _, fs in os.walk(root):
            if '/.godot' in d: continue
            for f in fs:
                if f.endswith(('.ogg', '.mp3', '.wav')): _FILES.setdefault(f, os.path.join(d, f))
    if name not in _PCM:
        fp = _FILES.get(name)
        if not fp: _PCM[name] = None
        else:
            raw = subprocess.run(['ffmpeg', '-v', 'quiet', '-i', fp, '-ac', '1', '-ar', '44100', '-f', 'f32le', '-'], capture_output=True).stdout
            _PCM[name] = np.frombuffer(raw, dtype=np.float32)
    return _PCM[name]

ACUT_RE = re.compile(r'^(\S+) (stopped|freed|swapped for \S+) at ([\d.]+)/([\d.]+) s, (-?\d+) dB')
def acuts(evs):
    """a sound player stopped/freed/swapped mid-way; counted as an audible cut only if the file still had sound in
    the next 80 ms (level after the cut = file RMS there + the player's estimated gain > -42 dBFS)"""
    out = []
    for e in evs:
        if e['ev'] != 'acut': continue
        m = ACUT_RE.match(e.get('arg', ''))
        if not m: continue
        nm, how, pos, ln, db = m.group(1), m.group(2), float(m.group(3)), float(m.group(4)), float(m.group(5))
        x = _pcm(nm)
        if x is None or len(x) == 0: continue   # (a node name, not a file: unknown)
        if how == 'stopped' and pos > ln - 0.2: continue   # (the reported position trails the output by a mix buffer: a natural end)
        a = int(pos * 44100); seg = x[a:a + 3528]
        if len(seg) < 64: continue
        lv = 20 * np.log10(max(1e-9, float(np.sqrt(np.mean(seg.astype(np.float64) ** 2))))) + db
        if lv > -42.0: out.append({'kind': 'acut', 't': e['t'], 'what': f'{e["arg"]} (still {lv:.0f} dBFS after)'})
    return out

def attach(gl, evs):
    tr = [e for e in evs if e['ev'] not in ('rec_start', 'rec_end', 'acut', 'handoff')]
    for g in gl:
        best = None
        for e in tr:
            dt = g['t'] - e['t']
            if -WIN <= dt <= WIN and (best is None or abs(dt) < abs(best[1])): best = (e, dt)
        g['near'] = (best[0]['ev'] + ('' if not best[0].get('arg') else ':' + str(best[0]['arg']))) if best else 'none'
        g['dt'] = round(best[1], 2) if best else None
    return gl

def main():
    a = sys.argv[1:]
    pre = a[0]
    rows, evs = load_rows(pre + '.jsonl')
    HANDED.update(e['fr'] for e in evs if e['ev'] == 'handoff')
    gl = frame_glitches(rows)
    au, dur = audio_glitches(pre + '.f32', rows)
    span = rows[-1]['t'] if rows else 0
    gl = attach(gl + au + acuts(evs), evs)
    by = {}
    for g in gl: by.setdefault(g['near'].split(':')[0], {}).setdefault(g['kind'], 0); by[g['near'].split(':')[0]][g['kind']] += 1
    print(f'{pre}: {len(rows)} frames over {span:.1f} s, audio {dur:.1f} s, {len(evs)} events, {len(gl)} glitches')
    for k, v in sorted(by.items()): print(f'  {k:<22} ' + '  '.join(f'{kk} {vv}' for kk, vv in sorted(v.items())))
    if '--quiet' not in a:
        for g in sorted(gl, key=lambda g: g['t']):
            print(f'    t={g["t"]:7.2f} {g["kind"]:<6} near {g["near"]} ({g["dt"]}) : {g["what"]}')
    if '--json' in a: json.dump(gl, open(a[a.index('--json') + 1], 'w'), indent=0)

if __name__ == '__main__':
    main()
