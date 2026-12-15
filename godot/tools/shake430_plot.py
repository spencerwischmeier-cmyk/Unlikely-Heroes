#!/usr/bin/env python3
"""shake430: amplitude-over-time plot of one fight, before (--no-shake430) and after, from --shake430-log TSVs.
Usage: shake430_plot.py before.tsv after.tsv out.png "title"
Plots the lens movement at the peak of the shake noise (cm, from trauma: min(s,1.5)^2 x 6 cm x 1.6) over play time
(cutscene / paused time left out, so the fights line up from the first playable frame)."""
import csv, sys
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

def amp_cm(s):
    s = min(s, 1.5); return s * s * 6.0 * 1.6

def series(fn):
    ts, a = [], []; pt = None; play = 0.0
    for r in csv.reader(open(fn), delimiter='\t'):
        if len(r) < 11 or r[1] != 'F': continue
        t = float(r[0])
        if r[10] == 'play':
            if pt is not None: play += t - pt
            ts.append(play); a.append(amp_cm(float(r[2])))
        pt = t
    return ts, a

before, after, out, title = sys.argv[1:5]
INK, INK2, GRID, SER = '#191919', '#666666', '#e6e6e6', '#257de0'
fig, axs = plt.subplots(2, 1, figsize=(10, 5.2), sharex=True, sharey=True, dpi=150)
for ax, fn, lab in zip(axs, [before, after], ['Before (--no-shake430)', 'After (shake430)']):
    t, a = series(fn)
    ax.fill_between(t, a, color=SER, alpha=0.18, linewidth=0)
    ax.plot(t, a, color=SER, linewidth=1.2)
    ax.set_title(lab, loc='left', fontsize=10, color=INK)
    for y, txt in [(1.0, 'noticeable'), (10.0, 'big moment')]:
        ax.axhline(y, color=INK2, linewidth=0.8, linestyle=(0, (3, 3)))
        ax.text(1.0, y, ' ' + txt, transform=ax.get_yaxis_transform(), color=INK2, fontsize=8, va='center')
    ax.grid(axis='y', color=GRID, linewidth=0.8); ax.set_axisbelow(True)
    for s in ['top', 'right']: ax.spines[s].set_visible(False)
    for s in ['left', 'bottom']: ax.spines[s].set_color(GRID)
    ax.tick_params(colors=INK2, labelsize=8)
    ax.set_ylabel('shake (cm)', color=INK2, fontsize=9)
axs[1].set_xlabel('play time (s)', color=INK2, fontsize=9)
fig.suptitle(title, x=0.01, ha='left', fontsize=12, color=INK)
fig.tight_layout()
fig.savefig(out)
