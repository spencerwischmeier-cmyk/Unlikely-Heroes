#!/usr/bin/env python3
## vo282 step 3: per-line trims (-> /tmp/vo/gains.json, copy to scripts/level/vo282/vo282_gains.json), the per-speaker spread table before/after and the 20 worst outliers.
import json, statistics as st, re
L = json.load(open('/tmp/vo/lines.json'))
d = json.load(open('/home/user/unlikely-heroes/godot/audio/voice/script.json'))
TXT = {}
for k, v in d.items():
    if k.startswith('_'): continue
    if isinstance(v, list):
        for r in v: TXT[r[0]] = r[2]
    else:
        for kk, arr in v.items():
            for j, t in enumerate(arr): TXT['%s_%s_%d' % (k, kk, j + 1)] = t
QUIET = re.compile(r'\[[^\]]*(soft|quiet|mutter|whisper|\blow\b|under (his|her) breath|hush|murmur|mumbl)[^\]]*\]', re.I)
LOUD = re.compile(r'\[[^\]]*(shout|yell|scream|panick|furious|roar|bellow|cheer)[^\]]*\]', re.I)
by = {}
for r in L: by.setdefault(r['who'], []).append(r)
TOL = 1.0; CAP = 4.0; PEAK = 1.0   # dBTP after gain: the Voice bus compressor and the master limiter catch the top
gains = {}
med = {w: st.median(r['played'] for r in rs) for w, rs in by.items()}
# speakers out of step: cast speakers on the Voice channel vs Dodger (Vesk keeps voice176's deliberate +2 lift)
CAST = [w for w, rs in by.items() if rs[0]['src'] == 'snd' and w not in ('vesk',)]
ref = med['dodger']
spk_off = {}
for w in CAST:
    d = med[w] - ref
    if abs(d) > 1.0 and len(by[w]) >= 3: spk_off[w] = -(d - (1.0 if d > 0 else -1.0))
for r in L:
    w = r['who']
    target = med[w] + spk_off.get(w, 0.0)
    dev = r['played'] - target
    t = TXT.get(r['id'], '')
    lo = 3.0 if QUIET.search(t) else TOL     # a quiet delivery may sit up to 3 dB under its speaker
    hi = 2.0 if LOUD.search(t) else TOL      # a shout up to 2 dB over
    r['tag'] = 'quiet' if QUIET.search(t) else ('loud' if LOUD.search(t) else '')
    g = 0.0
    if dev > hi: g = -(dev - hi)
    elif dev < -lo: g = -(dev + lo)
    g += 0.0
    g = max(-CAP, min(CAP, g))
    if r['dur'] < 0.8: g = max(-3.0, min(3.0, g))
    if g > 0 and r['peak'] is not None: g = min(g, max(0.0, PEAK - r['peak']))
    r['gain'] = round(g, 1); r['dev'] = dev
    if abs(r['gain']) >= 0.1: gains[r['id']] = r['gain']
    r['dev2'] = r['played'] + r['gain'] - target
json.dump(L, open('/tmp/vo/lines_g.json','w'))
json.dump(dict(sorted(gains.items())), open('/tmp/vo/gains.json','w'), indent=0)
print('speaker offsets', spk_off)
print('lines with a gain', len(gains), 'of', len(L))
def table(key):
    for w, rs in sorted(by.items(), key=lambda x: -len(x[1])):
        v = sorted(key(r) for r in rs)
        print('| %s | %d | %.1f | %.1f | %.1f | %.1f |' % (w, len(v), v[0], st.median(v), v[-1], v[-1]-v[0]))
print('BEFORE'); table(lambda r: r['played'])
print('AFTER'); table(lambda r: r['played'] + r['gain'])
w = sorted(L, key=lambda r: -abs(r['dev']))[:20]
print('WORST')
for r in w: print('| %s | %s | %s | %.1f | %+.1f | %+.1f | %+.1f | %.1f | %.2f |' % (r['id'], r['who'], r['tag'], r['played'], r['dev'], r['gain'], r['dev2'], r['peak'], r['dur']))
