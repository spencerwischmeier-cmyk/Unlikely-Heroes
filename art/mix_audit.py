"""Mix audit: reads a game log made with `-- --snd-log --mix-log` and reports how the in-game mix stacks up.
   python3 art/mix_audit.py run.log [more.log ...]
 - one-shot plays per sound (from the [snd] lines): the most played, and the most played that have one file only
   (no _<n> variants, so only pitch keeps them apart)
 - pile-ups (from the [mix] lines, sampled every 0.25 s): how many one-shots ring at once, how often the 2D pool
   (20 players) and 3D pool (32) are full (a full pool cuts the oldest sound, whatever it is), copies of one sound
   ringing together, and an estimated summed loudness per sample (each file's LUFS from art/loudness_audit.py's
   measure() + its volume_db, 3D ones less 20*log10(distance / 8 m)), with the loudest moments and what made them
 - voice lines that started while the 2D/3D pools were full"""
import collections, math, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'sfx')
_lufs = {}

def lufs(name):
    """the family's level (first file of name or name_<n>), cached"""
    if name in _lufs: return _lufs[name]
    import loudness_audit as la
    fs = sorted(f for f in os.listdir(SFX) if re.match(re.escape(name) + r'(_\d+)?\.(ogg|mp3)$', f))
    v = la.measure(os.path.join(SFX, fs[0]))[0] if fs else -20.0
    _lufs[name] = v
    return v

def main(paths):
    plays = collections.Counter(); samples = []
    for p in paths:
        for l in open(p, errors='replace'):
            if l.startswith('[snd] ') and not l.startswith('[snd] loop3'): plays[l.split()[1]] += 1
            elif l.startswith('[mix] '):
                head, _, rest = l[6:].partition(' ')
                parts = rest.split(' | ')
                toks = parts[0].split()[1:]
                samples.append((float(head), toks, parts[1].strip() if len(parts) > 1 else '', parts[2].strip() if len(parts) > 2 else '-'))
    names = set(os.path.splitext(f)[0] for f in os.listdir(SFX) if f.endswith(('.ogg', '.mp3')))
    fams = collections.Counter(re.sub(r'_\d+$', '', n) for n in names if re.search(r'_\d+$', n))
    print(f'== {sum(plays.values())} one-shot plays, {len(plays)} sounds')
    print('-- most played:')
    for n, c in plays.most_common(25): print(f'   {n:28s} {c:5d}  files={fams.get(n, 0) + (1 if n in names else 0)}')
    print('-- most played with a single file:')
    k = 0
    for n, c in plays.most_common():
        if fams.get(n, 0) == 0 and c >= 20:
            print(f'   {n:28s} {c:5d}'); k += 1
            if k >= 20: break
    if not samples: return
    n2 = []; n3 = []; tot = []; full2 = full3 = 0; dup = collections.Counter(); loud = []
    for t, toks, loops, vo in samples:
        a2 = [x for x in toks if '/' not in x]; a3 = [x for x in toks if '/' in x]
        n2.append(len(a2)); n3.append(len(a3))
        full2 += len(a2) >= 20; full3 += len(a3) >= 32
        e = 0.0; parts = collections.Counter()
        for x in toks:
            nm, _, rest = x.partition('@')
            db, _, dist = rest.partition('/')
            try: lv = lufs(nm) + float(db)
            except ValueError: continue
            if dist:
                d = float(dist.rstrip('m'))
                lv -= 20 * math.log10(max(d, 8.0) / 8.0)
            e += 10 ** (lv / 10); parts[nm] += 10 ** (lv / 10)
        c = collections.Counter(x.partition('@')[0] for x in toks)
        for nm, k in c.items():
            if k >= 4: dup[nm] += 1
        tot.append(10 * math.log10(e) if e > 0 else -99)
        loud.append((tot[-1], t, parts, len(toks), vo))
    s = len(samples)
    pct = lambda v, q: sorted(v)[min(len(v) - 1, int(q * len(v)))]
    print(f'== {s} mix samples (0.25 s)')
    print(f'   2D ringing at once: median {pct(n2, .5)}  p95 {pct(n2, .95)}  max {max(n2)}  pool full {100 * full2 / s:.1f}% of samples')
    print(f'   3D ringing at once: median {pct(n3, .5)}  p95 {pct(n3, .95)}  max {max(n3)}  pool full {100 * full3 / s:.1f}% of samples')
    print(f'   est. summed one-shot level: median {pct(tot, .5):.1f}  p95 {pct(tot, .95):.1f}  max {max(tot):.1f} LUFS-ish')
    print('-- sounds with 4+ copies ringing together (samples):')
    for nm, k in dup.most_common(15): print(f'   {nm:28s} {k}')
    print('-- loudest moments:')
    for lv, t, parts, k, vo in sorted(loud, reverse=True)[:8]:
        top = ', '.join(f'{n} {10 * math.log10(v):.0f}' for n, v in parts.most_common(4))
        print(f'   t={t:7.1f} {lv:6.1f}  n={k:2d}  voice={vo}  top: {top}')
    contrib = collections.Counter()
    for lv, t, parts, k, vo in sorted(loud, reverse=True)[:max(1, s // 20)]:
        for n, v in parts.items(): contrib[n] += v
    tsum = sum(contrib.values()) or 1
    print('-- share of the energy in the loudest 5% of samples:')
    for n, v in contrib.most_common(12): print(f'   {n:28s} {100 * v / tsum:5.1f}%')

if __name__ == '__main__':
    main(sys.argv[1:])
