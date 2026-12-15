#!/usr/bin/env python3
"""shake430: summarise --shake430-log TSVs. Usage: shake430_sum.py a.tsv [b.tsv ...]

Per run: per source (script:line:function) the requests, mean/max size asked and got, nearest-bot distance;
then how the camera spent the play time: shake amplitude bands (cm of lens movement at the peak of the noise,
from trauma: min(s,1.5)^2 x 6 cm x 1.6), how many separate shake "events" (trauma rising from rest) and how
often small ones came back to back, the biggest jolt vs the typical small one, shake while paused / locked /
in a cutscene, recoil kick (deg of aim pitch it adds), and HUD wobble (px)."""
import csv, sys, collections

def amp_cm(s):
    s = min(s, 1.5); return s * s * 6.0 * 1.6

for fn in sys.argv[1:]:
    req = collections.defaultdict(list); frames = []
    for r in csv.reader(open(fn), delimiter='\t'):
        if len(r) < 3 or r[0] == 't': continue
        if r[1] == 'REQ':
            if len(r) >= 9: req[r[5]].append((float(r[3]), float(r[4]), float(r[7]), float(r[0]), float(r[6])))   # raw asked got src fxd botd scale
            else: req[r[4]].append((float(r[2]), float(r[3]), float(r[5]), float(r[0]), -1.0))           # older rows
        elif r[1] == 'F' and len(r) >= 12: frames.append(r)
    print('=== %s' % fn)
    print('  %-40s %4s %6s %6s %6s %6s %6s' % ('source', 'n', 'asked', 'got', 'gotmax', 'fxd', 'botd'))
    for k, v in sorted(req.items(), key=lambda kv: -len(kv[1])):
        ds = [x[2] for x in v if x[2] >= 0]; fs = [x[4] for x in v if x[4] >= 0]
        print('  %-40s %4d %6.2f %6.2f %6.2f %6s %6s' % (k[:40], len(v), sum(x[0] for x in v) / len(v), sum(x[1] for x in v) / len(v), max(x[1] for x in v),
              '%.0f' % (sum(fs) / len(fs)) if fs else '-', '%.0f' % (sum(ds) / len(ds)) if ds else '-'))
    # time bands (play only)
    tot = collections.Counter(); band = collections.Counter(); bad = collections.Counter()
    prev_t = None; prev_s = 0.0; events = []; kick_max = 0.0; hud_max = 0.0; aimdeg = 0.0; aimcm = 0.0; aim_t = 0.0
    for r in frames:
        t = float(r[0]); s = float(r[2]); st = r[10]
        dt = (t - prev_t) if prev_t is not None else 0.0; prev_t = t
        a = amp_cm(s)
        tot[st] += dt
        if st != 'play' and a > 0.3: bad[st] += dt
        if st == 'play':
            b = 'none' if a < 0.1 else ('tiny<1cm' if a < 1 else ('small<4cm' if a < 4 else ('mid<10cm' if a < 10 else 'big')))
            band[b] += dt
        if s > prev_s + 0.05: events.append((t, s))
        prev_s = s
        kick_max = max(kick_max, float(r[5])); hud_max = max(hud_max, float(r[9]))
        if st == 'play':
            aimdeg = max(aimdeg, float(r[7])); aimcm = max(aimcm, float(r[8]))
            if float(r[7]) > 0.05 or float(r[8]) > 1.0: aim_t += dt
    play = tot['play'] or 1
    print('  play %.0f s: ' % play + ', '.join('%s %.1f%%' % (k, 100 * band[k] / play) for k in ['none', 'tiny<1cm', 'small<4cm', 'mid<10cm', 'big']))
    small = [e for e in events if e[1] < 0.7]; big = [e for e in events if e[1] >= 1.2]
    b2b = sum(1 for i in range(1, len(small)) if small[i][0] - small[i - 1][0] < 1.5)
    print('  jolts %d (small<0.7: %d, back-to-back within 1.5 s: %d; big>=1.2: %d); peak amp %.1f cm; typical small %.2f cm' % (
        len(events), len(small), b2b, len(big), max([amp_cm(e[1]) for e in events] + [0]), (sum(amp_cm(e[1]) for e in small) / len(small)) if small else 0))
    print('  not playing: ' + ', '.join('%s %.1fs (shaking %.1fs)' % (k, tot[k], bad[k]) for k in tot if k != 'play'))
    print('  recoil kick max %.2f; aim ray off the steady lens: max %.2f deg / %.1f cm, %.1f s of play; HUD wobble max %.1f px' % (kick_max, aimdeg, aimcm, aim_t, hud_max))
    noticeable = [e for e in events if amp_cm(e[1]) >= 1.0]
    nsm = [e for e in noticeable if e[1] < 0.7]
    print('  per minute of play: jolts %.1f, noticeable (>=1 cm) %.1f, noticeable small %.1f, noticeable small back-to-back %d' % (
        60 * len(events) / play, 60 * len(noticeable) / play, 60 * len(nsm) / play, sum(1 for i in range(1, len(nsm)) if nsm[i][0] - nsm[i - 1][0] < 1.5)))
