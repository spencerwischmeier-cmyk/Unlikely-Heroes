"""sound498: how soon the same take of one of Vesk's moves comes round again. python3 tools/sound498_sum.py <file> [...]   (run anywhere)
Reads a repeat271 log (--repeat271-log=<f> --repeat271-wav) or a sound497 log (--sound497-log=<f>). Per sound: plays, takes, and of the
plays that follow another within 4 s: the same take twice running (1 back), the same as two before (A B A), and the shortest cycle."""
import sys, collections
MOVES = {'land', 'land_heavy', 'dash', 'dash_whoosh', 'hook_fire', 'hook_latch', 'rope_swing', 'grind_start', 'double_jump', 'jet_ignite', 'jump',
         's497_grab', 's497_unhook', 's497_railoff'}
NEAR = 4.0
for path in sys.argv[1:]:
    P = collections.defaultdict(list)
    for l in open(path):
        p = l.rstrip('\n').split('\t')
        if len(p) >= 8 and p[1] == 'sfx':
            if p[7].split('|')[1] != '-1': continue                    # a 3D sound: a bot's or Dodger's, not Vesk's own
            t, k, f = float(p[0]), p[2], p[3]
        elif len(p) >= 6 and p[0] == 'S': t, k, f = float(p[1]), p[2], p[3]
        else: continue
        if k in MOVES or k.startswith('step_'): P[k].append((t, f.replace('s497_', '') if not k.startswith('s497_') else f))
    print(f'\n{path}\n{"sound":14s}{"plays":>6s}{"takes":>6s}{"close":>6s}{"1 back":>7s}{"2 back":>7s}{"same take again: median s":>27s}{"under 1.5 s":>13s}')
    tot = [0, 0, 0, 0]
    for k, L in sorted(P.items()):
        near = one = two = soon = 0; last = {}; gaps = []
        for i, (t, f) in enumerate(L):
            if i and t - L[i - 1][0] < NEAR:
                near += 1; one += L[i - 1][1] == f
                two += i > 1 and L[i - 2][1] == f and t - L[i - 2][0] < 2 * NEAR
            if f in last:
                gaps.append(t - last[f]); soon += gaps[-1] < 1.5
            last[f] = t
        g = sorted(gaps)[len(gaps) // 2] if gaps else 0
        print(f'{k:14s}{len(L):6d}{len(set(f for _, f in L)):6d}{near:6d}{one:7d}{two:7d}{g:27.1f}{soon:13d}')
        for j, v in enumerate((near, one, two, soon)): tot[j] += v
    print(f'{"all":14s}{sum(map(len, P.values())):6d}{"":6s}{tot[0]:6d}{tot[1]:7d}{tot[2]:7d}{"":27s}{tot[3]:13d}')
