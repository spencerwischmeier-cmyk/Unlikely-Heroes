"""mix496: read --mix496-log=<out.tsv> files and print what sticks out in the mix.
python3 tools/mix496_sum.py run1.tsv [run2.tsv ...]   (columns are described in scripts/level/mix496/mix496_log.gd)
  limiter   half seconds in which the Master limiter had to pull down more than 3 / 6 / 9 dB, and what played then
  stacks    3 or more starts of one clip family, or 6 or more starts in all, within 0.15 s, that can be heard
  loops     loops heard for a long unbroken time, and loops still running at the end
  repeats   a clip family started more than once within 1.5 s / the most started a minute, heard ones only
"""
import collections, re, sys

HEARD = -45.0


def fam(n):
    return re.sub(r"[_]?\d+$", "", n)


def load(p):
    S, P, L, end = [], [], {}, 0.0
    done = []
    for r in open(p):
        r = r.rstrip("\n").split("\t")
        try:
            t = float(r[1])
            if r[0] == "S":
                S.append(dict(t=t, z=r[2], fight=r[3] == "1", talk=r[4] == "1", n=r[5], bus=r[6], db=float(r[7]), d=float(r[8]), at=(r[9], r[10])))
            elif r[0] == "P":
                P.append((t, r[2], r[3] == "1", r[4] == "1", float(r[5]), [float(x) for x in r[6:11]]))
            elif r[0] == "L+":
                L[r[3]] = dict(t0=t, z=r[2], n=r[4], bus=r[5], at=(r[8], r[9]), lv=[], t1=None)
            elif r[0] == "LA" and r[2] in L:
                L[r[2]]["lv"].append((t, float(r[3])))
            elif r[0] == "L-" and r[2] in L:
                L[r[2]]["t1"] = t
                done.append(L.pop(r[2]))
        except (IndexError, ValueError):
            continue
        end = max(end, t)
    return S, P, done, list(L.values()), end


def main():
    for p in sys.argv[1:]:
        S, P, done, live, end = load(p)
        A = [s for s in S if s["db"] > HEARD and not s["bus"].startswith("Music")]
        print("\n##", p.split("/")[-1], "%.0f s, %d starts, %d heard" % (end, len(S), len(A)))
        for mode in (False, True):
            q = [x for x in P if x[2] == mode]
            if not q:
                continue
            gr = [x[4] + 3.3 for x in q]
            print("limiter %s: %d half s; over 3 dB %.1f%%, over 6 dB %.1f%%, over 9 dB %.1f%%; worst %.1f dB; bus peaks %s" % (
                "fight" if mode else "calm", len(q), *[100.0 * sum(g > k for g in gr) / len(q) for k in (3, 6, 9)], max(gr),
                " ".join("%s %.1f" % (b, max(x[5][i] for x in q)) for i, b in enumerate(["Music", "SFX", "Amb", "World", "Voice"]))))
        who = collections.Counter()
        for x in P:
            if x[4] + 3.3 > 6:
                near = sorted((s for s in A if x[0] - 0.9 < s["t"] <= x[0] + 0.05), key=lambda s: -s["db"])[:2]
                for s in near:
                    who[fam(s["n"])] += 1
        print("  loudest starts in the half seconds over 6 dB:", ", ".join("%s %d" % k for k in who.most_common(14)))
        for x in sorted(P, key=lambda x: -x[4])[:6]:
            near = sorted((s for s in A if x[0] - 0.9 < s["t"] <= x[0] + 0.05), key=lambda s: -s["db"])[:6]
            print("  %.1f %s +%.1f dB, SFX %.1f World %.1f Voice %.1f: %s" % (x[0], x[1], x[4] + 3.3, x[5][1], x[5][3], x[5][4], ", ".join("%s %.0f" % (s["n"], s["db"]) for s in near)))
        same, big = collections.Counter(), []
        i = 0
        while i < len(A):
            w = [s for s in A[i:i + 40] if s["t"] - A[i]["t"] <= 0.15]
            c = collections.Counter(fam(s["n"]) for s in w)
            hit = [k for k, v in c.items() if v >= 3]
            for k in hit:
                same[k] += 1
            if len(w) >= 6:
                big.append((len(w), A[i]["t"], A[i]["z"], c))
            i += len(w) if (hit or len(w) >= 6) else 1
        print("stacks of one family (3+ in 0.15 s):", ", ".join("%s %d" % k for k in same.most_common(12)) or "none")
        print("stacks of 6+ starts: %d" % len(big), "; ".join("%.0f s %s %s" % (t, z, dict(c)) for n, t, z, c in sorted(big, key=lambda b: -b[0])[:5]))
        rep, cnt, last = collections.Counter(), collections.Counter(), {}
        for s in A:
            f = fam(s["n"])
            cnt[f] += 1
            if s["t"] - last.get(f, -99) < 1.5:
                rep[f] += 1
            last[f] = s["t"]
        print("again within 1.5 s:", ", ".join("%s %d/%d" % (k, v, cnt[k]) for k, v in rep.most_common(16)))
        print("most started a minute:", ", ".join("%s %.1f" % (k, v * 60 / max(end, 1)) for k, v in cnt.most_common(16)))
        runs = []
        for l in done + live:
            run0 = prev = None
            best = (0, 0, 0)
            for t, db in l["lv"]:
                if db < HEARD:
                    continue
                if prev is None or t - prev > 4.5:
                    run0 = t
                prev = t
                if t - run0 > best[0]:
                    best = (t - run0, run0, db)
            if best[0] > 60:
                runs.append((best, l))
        print("loops heard for over 60 s on end:")
        for b, l in sorted(runs, key=lambda r: -r[0][0])[:16]:
            print("  %s (%s) at %s: %.0f s from %.0f s, about %.0f dB%s" % (l["n"], l["bus"], ",".join(l["at"]), b[0], b[1], b[2], "" if l["t1"] else ", still running at the end"))


main()
