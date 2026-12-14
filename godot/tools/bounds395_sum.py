#!/usr/bin/env python3
"""bounds395 summary: python3 tools/bounds395_sum.py <runs/probe.log> [<before runs/probe.log>]

Reads the SPOT lines of a `--bounds395-probe=<dir> --bounds395-from=<walk>/spots.json` run (Vesk ran at each spot)
and prints confirmed mismatches by kind, grouped into places (same kind within 6 m), split into unmarked and
"[marked by bounds395]". With a second log, prints before -> after per kind."""
import re, sys, collections

RX = re.compile(r'SPOT ([+-]) (\w+)\s+(\w+)\s+at (\S+) (\S+) (\S+)\s+dir (\S+) deg\s+seen (\d+)\s+ran \S+ of \S+ m\s+(\S+)\s+(.*)')

def places(path):
    conf = []
    for l in open(path):
        m = RX.match(l)
        if m and m.group(1) == '+':
            conf.append(dict(kind=m.group(2), at=tuple(float(m.group(i)) for i in (4, 5, 6)), isl=m.group(9),
                             marked='[marked by bounds395]' in m.group(10), why=m.group(10)))
    cl = []
    for c in conf:
        for g in cl:
            if g['kind'] == c['kind'] and sum((a - b) ** 2 for a, b in zip(g['at'], c['at'])) < 36:
                g['n'] += 1; g['marked'] = g['marked'] and c['marked']; break
        else:
            cl.append(dict(c, n=1))
    return conf, cl

def count(cl, marked=None):
    return collections.Counter(g['kind'] for g in cl if marked is None or g['marked'] == marked)

if __name__ == '__main__':
    conf, cl = places(sys.argv[1])
    print('confirmed spots %d, places %d' % (len(conf), len(cl)))
    print('places by kind', dict(count(cl)))
    print('unmarked places', dict(count(cl, False)))
    print('marked places  ', dict(count(cl, True)))
    if len(sys.argv) > 2:
        _, b = places(sys.argv[2])
        bk, ak = count(b, False), count(cl, False)
        for k in sorted(set(bk) | set(ak)):
            print('  %-5s before %3d -> after %3d unmarked' % (k, bk[k], ak[k]))
