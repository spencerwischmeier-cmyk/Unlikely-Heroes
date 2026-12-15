#!/usr/bin/env python3
"""shotid433: summarise a --shotid433-probe TSV.  Usage: shotid433_sum.py probe.tsv [--detail]

Per weapon state: the colour (hue) of each piece a shot makes (bolt, its light, trail, bolt head, muzzle flash core and
light, muzzle sparks) against the bolt's own colour, flagging a coloured piece more than 35 deg of hue away; the fire
sounds (starts a second, the most copies of one sound playing at once, its length); the impact pieces (surface colours,
listed apart); the flash's distance from the drawn muzzle. Then the swaps: time from the equip to the new gun's first
flash and fire sound, and anything of the old gun made after the swap."""
import csv, sys, colorsys, collections

def hue(hx):
    if hx in ('-', ''): return None, 0
    r, g, b = int(hx[0:2], 16) / 255, int(hx[2:4], 16) / 255, int(hx[4:6], 16) / 255
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    return h * 360, s

def hdist(a, b):
    d = abs(a - b) % 360
    return min(d, 360 - d)

FIRE_SND = {'blaster', 'blaster_snap', 'blaster_tail', 'lance_vent', 'scatter_fire', 'scatter_rack', 'explode_sub',
            'lobber_fire', 'seeker_fire', 'seeker_whir'}
WPN_SND = {'arc_lancer': {'blaster', 'blaster_snap', 'blaster_tail', 'lance_vent'},
           'scatter_bloom': {'scatter_fire', 'scatter_rack'},
           'thump_lobber': {'lobber_fire', 'lobber_airburst'},
           'seeker_hive': {'seeker_fire', 'seeker_whir', 'hive_lock', 'hive_lock_full'}}

def role(src):
    s = src
    if 'combat:_light' in s: return 'bolt light'
    if 'combat:_spawn' in s: return 'bolt'
    if 'weapon_feel:trail' in s: return 'trail'
    if 'bolt_head' in s: return 'bolt head'
    if 'weapon_feel:impact' in s or 'hitsurf381' in s or 'impactfx336' in s or 'weapon138:impact' in s or 'weapon138:_impact' in s: return 'impact'
    if 'weapon138:_fire' in s or 'fx59' in s or 'muzzle' in s: return 'muzzle fx'
    if 'combat:' in s or 'weapon_feel' in s or 'weapon138' in s: return 'other:' + s.split('>')[0]
    return None   # the level around (ambient)

def main(fn, detail):
    rows = [r for r in csv.reader(open(fn), delimiter='\t') if len(r) > 2 and r[0] != 't']
    by = collections.OrderedDict()
    for r in rows:
        by.setdefault(r[2], []).append(r)
    print('== %s' % fn)
    flags = []
    for stt, rs in by.items():
        if '>' in stt: continue
        shots = [r for r in rs if r[1] == 'SHOT']
        span = (float(shots[-1][0]) - float(shots[0][0])) if len(shots) > 1 else 0
        pieces = collections.defaultdict(collections.Counter)
        impacts = collections.Counter()
        for r in rs:
            if r[1] == 'NODE':
                ro = role(r[5])
                if ro is None: continue
                if ro == 'impact': impacts[(r[4], r[5].split('>')[0])] += 1
                else: pieces[ro][r[4]] += 1
            elif r[1] == 'FLASH':
                pieces['flash core'][r[4]] += 1; pieces['flash light'][r[5]] += 1
        ref = pieces['flash core'].most_common(1)[0][0] if pieces['flash core'] else None   # the gun's colour at this level
        rh, rs_ = hue(ref) if ref else (None, 0)
        line = []
        for k, cnt in sorted(pieces.items()):
            if not cnt: continue
            for hx, n in cnt.most_common(3):
                h, s = hue(hx)
                bad = h is not None and rh is not None and s > 0.25 and rs_ > 0.25 and hdist(h, rh) > 35
                line.append('%s %s%s' % (k, hx, ' (OFF %.0f deg)' % hdist(h, rh) if bad else ''))
                if bad: flags.append('%s: %s %s vs gun %s' % (stt, k, hx, ref))
        snd = collections.defaultdict(lambda: [0, 0, 0.0, []])
        for r in rs:
            if r[1] == 'SND' and (r[3] in FIRE_SND or r[3].startswith('impact_') or r[3] in ('bolt_hit', 'lobber_airburst', 'explode_small', 'explode_big', 'lobber_explode', 'debris', 'seeker_hit')):
                e = snd[r[3]]; e[0] += 1; e[2] = float(r[5]); e[3].append(float(r[0]))
        for k, e in snd.items():   # copies ringing at once: starts within one file length (headless players never stop)
            ts = e[3]; j = 0
            for i in range(len(ts)):
                while ts[i] - ts[j] >= e[2] and j < i: j += 1
                e[1] = max(e[1], i - j + 1)
        fd = [float(r[5]) for r in rs if r[1] == 'FLASH' and False]
        fl_mz = [float(r[6]) for r in rs if r[1] == 'FLASH' and r[6] not in ('', '-1.000')]
        print('-- %s: %d shots in %.1f s' % (stt, len(shots), span))
        print('   pieces: ' + '; '.join(line))
        if impacts: print('   impact: ' + ', '.join('%s %s x%d' % (k[0], k[1], n) for k, n in impacts.most_common(4)))
        print('   sounds: ' + ', '.join('%s x%d (%.1f/s) max %d at once, %.2f s' % (k, v[0], v[0] / span if span else 0, v[1], v[2]) for k, v in sorted(snd.items())))
        if fl_mz: print('   flash vs drawn muzzle: median %.2f m, max %.2f m' % (sorted(fl_mz)[len(fl_mz) // 2], max(fl_mz)))
    print('== swaps')
    for stt, rs in by.items():
        if not stt.endswith('after'): continue
        a, b = stt.replace(' after', '').split('>')
        after = [r for r in rs if r[2].endswith('after')]
        ff = next((float(r[7]) for r in after if r[1] == 'FLASH' and r[7] != ''), None)
        fmz = next((float(r[6]) for r in after if r[1] == 'FLASH' and r[7] != ''), None)
        fs = next((float(r[6]) for r in after if r[1] == 'SND' and r[3] in WPN_SND[b] and r[6] != ''), None)
        old_snd = [r[3] for r in after if r[1] == 'SND' and r[3] in WPN_SND[a] and r[3] not in WPN_SND[b]]
        old_fl = [r for r in after if r[1] == 'FLASH' and r[3] != b]
        print('  %-32s first flash %s (%.2f m off the muzzle), fire sound %s%s%s' % (stt.replace(' after', ''), '%.0f ms' % (ff * 1000) if ff is not None else 'NONE', fmz if fmz is not None else -1,
              '%.0f ms' % (fs * 1000) if fs is not None else 'NONE', ('; old gun sounds after: ' + ','.join(sorted(set(old_snd))) + ' x%d' % len(old_snd)) if old_snd else '',
              ('; old flash x%d' % len(old_fl)) if old_fl else ''))
        if old_snd: flags.append('%s: old gun sound after swap %s' % (stt, ','.join(sorted(set(old_snd)))))
    print('== flags (%d)' % len(flags))
    for x in flags: print('  ' + x)

main(sys.argv[1], '--detail' in sys.argv)
