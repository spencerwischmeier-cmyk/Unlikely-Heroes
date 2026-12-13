#!/usr/bin/env python3
"""reticle334 scorer. Reads the crops reticle334_log.gd saved in <dir>:
  <run>_plate_<weapon>_<state>_{k,w}.png   the reticle alone over flat black / flat white
  <run>_<i>_{bg,bare,bg2}.png              each sample's scene, without the reticle
The black/white pair gives the reticle's own colour and coverage per pixel. Coverage is a = 1 - (W - K), and the
premultiplied colour is K. So the reticle is laid over every scene exactly (out = K + (1 - a) * bg), and the same
scenes can be scored with another set of plates (--plates <dir>): the before and the after over identical scenes.

Score (per sample, weapon and state, for each viewer: normal, deutan, protan, tritan, Machado 2009 severity 1):
  - The reticle's footprint (a > 0.5; markers a > 0.35) is split into the core (its own colour is light, luminance
    > 0.3) and the outline (dark, < 0.12, and solid: a > OUT_A); blend pixels between the two count as neither.
  - The score is the higher of two WCAG contrast ratios, each between the composite and the scene at the same
    pixels: the median over the core, and the median over the outline.
  - A reticle reads when its core or its outline stands 3:1 off what is behind it (WCAG 1.4.11, non-text UI).
    Under 3 is a low-contrast frame.
  - Hit and kill markers are scored over their own footprint: the pixels where their plate differs from the idle
    plate, composite(state) against composite(idle).
State checks:
  - hit vs kill: the CIEDE2000 gap between the two markers' median colours, per viewer;
  - glance: whether its plate differs from the hit plate.
HUD overlap: idle footprint pixels where the scene with the HUD differs from the bare scene by more than the scene's
own drift (bg vs bg2).
Usage: r334_score.py <dir> [--plates <dir>] [--json out.json] [--quiet]
"""
import sys, os, re, glob, json
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from r334_cvd import sim, de2000, KINDS

WEAPONS = ["arc_lancer", "scatter_bloom", "thump_lobber", "seeker_hive"]
STATES = ["idle", "hit", "kill", "glance", "close"]
OUT_A = 0.6   # an outline pixel is solid ink (a soft shadow's faint edge is not scored as outline)

def load(p):
    return np.asarray(Image.open(p).convert('RGB'), float) / 255.0

def lum(rgb):
    c = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    return c[..., 0] * 0.2126 + c[..., 1] * 0.7152 + c[..., 2] * 0.0722

def cr(a, b):
    return (np.maximum(a, b) + 0.05) / (np.minimum(a, b) + 0.05)

class Plate:
    def __init__(self, k, w):
        self.k = k; self.cov = np.clip(1.0 - (w - k), 0.0, 1.0)
        self.a = self.cov.mean(-1)
        self.col = np.where(self.cov > 0.02, k / np.maximum(self.cov, 1e-3), 0.0)
    def over(self, bg):
        return np.clip(self.k + (1.0 - self.cov) * bg, 0, 1)

def plates(pdir, run):
    out = {}
    for w in WEAPONS:
        for s in STATES:
            k = os.path.join(pdir, f'{run}_plate_{w}_{s}_k.png'); ww = os.path.join(pdir, f'{run}_plate_{w}_{s}_w.png')
            if os.path.exists(k) and os.path.exists(ww): out[(w, s)] = Plate(load(k), load(ww))
    return out

def split(p):
    fp = p.a > 0.5
    lm = lum(np.clip(p.col, 0, 1))
    return fp & (lm > 0.3), (p.a > OUT_A) & (lm < 0.12)   # (blend pixels between the core and its outline count as neither)

def stroke_score(comp, ref, core, out, kind):
    lc, lr = lum(sim(comp, kind)), lum(sim(ref, kind))
    c1 = float(np.median(cr(lc[core], lr[core]))) if core.sum() > 8 else 1.0
    c2 = float(np.median(cr(lc[out], lr[out]))) if out.sum() > 8 else 1.0
    return max(c1, c2)

def score_run(d, run, P, quiet=False):
    meta = {}
    for f in glob.glob(os.path.join(d, '*.log')):
        for l in open(f, errors='ignore'):
            m = re.match(r'\[r334\] sample (\S+) (.*)', l)
            if m: meta[m.group(1)] = m.group(2).strip()
    tags = sorted({os.path.basename(p)[:-len('_bg.png')] for p in glob.glob(os.path.join(d, f'{run}_[0-9][0-9]_bg.png'))})
    rows = []
    for t in tags:
        bg = load(os.path.join(d, f'{t}_bg.png'))
        r = {'tag': t, 'run': run, 'meta': meta.get(t, '')}
        for w in WEAPONS:
            if (w, 'idle') not in P: continue
            pi = P[(w, 'idle')]
            ci, oi = split(pi)
            comp_i = pi.over(bg)
            for k in KINDS:
                r[f'{w}:idle:{k}'] = stroke_score(comp_i, bg, ci, oi, k)
                if (w, 'close') in P:
                    pc = P[(w, 'close')]
                    r[f'{w}:close:{k}'] = stroke_score(pc.over(bg), bg, ci, oi, k)
                for s in ('hit', 'kill'):
                    ps = P.get((w, s))
                    if ps is None: continue
                    comp_s = ps.over(bg)
                    diff = (np.abs(ps.k - pi.k).max(-1) > 0.06) | (np.abs(ps.cov - pi.cov).max(-1) > 0.06)
                    lm = lum(np.clip(ps.col, 0, 1))
                    core = diff & (ps.a > 0.35) & (lm > 0.3); out = diff & (ps.a > OUT_A) & (lm < 0.12)
                    r[f'{w}:{s}:{k}'] = stroke_score(comp_s, comp_i, core, out, k)
            if w == 'arc_lancer':
                ph, pk = P[(w, 'hit')], P[(w, 'kill')]
                dh = (np.abs(ph.k - pi.k).max(-1) > 0.06) & (ph.a > 0.5) & (lum(np.clip(ph.col, 0, 1)) > 0.3)
                dk = (np.abs(pk.k - pi.k).max(-1) > 0.06) & (pk.a > 0.5) & (lum(np.clip(pk.col, 0, 1)) > 0.3)
                for k in KINDS:
                    hm = np.median(sim(np.clip(ph.col, 0, 1), k)[dh], 0) if dh.any() else np.zeros(3)
                    km = np.median(sim(np.clip(pk.col, 0, 1), k)[dk], 0) if dk.any() else np.zeros(3)
                    r[f'hk_de:{k}'] = de2000(hm, km)
                pg = P.get((w, 'glance'))
                r['glance_same_as_hit'] = bool(pg is not None and np.abs(pg.k - ph.k).max() < 0.02 and np.abs(pg.cov - ph.cov).max() < 0.02)
                fp = pi.a > 0.3
                bare = os.path.join(d, f'{t}_bare.png'); bg2 = os.path.join(d, f'{t}_bg2.png')
                if os.path.exists(bare) and os.path.exists(bg2):
                    drift = np.abs(bg - load(bg2)).max(-1)
                    hud = (np.abs(bg - load(bare)).max(-1) > 0.15) & (drift < 0.05) & fp
                    r['hud_over'] = float(hud.sum() / max(1, fp.sum()))
                r['bg_lum'] = float(np.median(lum(bg)[fp]))
        rows.append(r)
    return rows

def summary(rows, label=''):
    runs = []
    for r in rows:
        if r['run'] not in runs: runs.append(r['run'])
    print(f"{label}{'fight':<18}{'n':>3}  lancer idle<3 N/D/P/T   hit<3  kill<3  near-wall<3  other weapons<3  hud  hk dE min  glance=hit")
    tot = {}
    for run in runs:
        rr = [r for r in rows if r['run'] == run]
        def c(key): return sum(r.get(key, 9) < 3 for r in rr)
        lo = '/'.join(str(c(f'arc_lancer:idle:{k}')) for k in KINDS)
        oth = sum(any(r.get(f'{w}:idle:normal', 9) < 3 for w in WEAPONS[1:]) for r in rr)
        hud = sum(r.get('hud_over', 0) > 0.05 for r in rr)
        de = min(min(r.get(f'hk_de:{k}', 99) for k in KINDS) for r in rr)
        gs = sum(r.get('glance_same_as_hit', False) for r in rr)
        print(f"{run:<18}{len(rr):>3}  {lo:>21}  {c('arc_lancer:hit:normal'):>6}  {c('arc_lancer:kill:normal'):>6}  {c('arc_lancer:close:normal'):>11}  {oth:>15}  {hud:>3}  {de:>9.1f}  {gs}/{len(rr)}")
        for k, v in (('n', len(rr)), ('idle', c('arc_lancer:idle:normal')), ('hit', c('arc_lancer:hit:normal')), ('kill', c('arc_lancer:kill:normal')),
                     ('close', c('arc_lancer:close:normal')), ('other', oth), ('hud', hud)):
            tot[k] = tot.get(k, 0) + v
    print(f"{'all':<18}{tot.get('n',0):>3}  idle {tot.get('idle',0)}  hit {tot.get('hit',0)}  kill {tot.get('kill',0)}  near-wall {tot.get('close',0)}  other weapons {tot.get('other',0)}  hud {tot.get('hud',0)}")
    return tot

def main():
    a = sys.argv[1:]
    d = a[0]
    pdir = a[a.index('--plates') + 1] if '--plates' in a else d
    runs = sorted({re.sub(r'_\d\d_bg\.png$', '', os.path.basename(p)) for p in glob.glob(os.path.join(d, '*_[0-9][0-9]_bg.png'))})
    rows = []
    for run in runs:
        P = plates(pdir, run)
        if not P:   # plates from another run of the same fight name, or any run
            cand = sorted(glob.glob(os.path.join(pdir, '*_plate_arc_lancer_idle_k.png')))
            if cand: P = plates(pdir, os.path.basename(cand[0]).split('_plate_')[0])
        rows += score_run(d, run, P)
    summary(rows)
    if '--json' in a: json.dump(rows, open(a[a.index('--json') + 1], 'w'), indent=0)
    if '--quiet' not in a:
        for r in rows:
            bad = [k for k in r if ':' in k and not k.startswith('hk_de') and isinstance(r[k], float) and r[k] < 3 and k.endswith(':normal')]
            if bad or r.get('hud_over', 0) > 0.05:
                print(f"  {r['tag']}: " + ', '.join(f"{k.replace(':normal','')} {r[k]:.2f}" for k in bad) + f" hud {r.get('hud_over',0):.2f} bgL {r.get('bg_lum',0):.2f} | {r['meta']}")

if __name__ == '__main__':
    main()
