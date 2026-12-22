#!/usr/bin/env python3
"""story495: story talk timeline from repeat271's TSV + flow432-log (which adds fight / zone / view state).

  godot --headless --path . -- --no-title --story-auto --flow-pace --teach-pace --no-cutscenes --flow-log \
      --lines210-log --beat-log --repeat271-log=<run>.tsv --flow432-log --save=<x>   > <run>.log
  tools/story495_tl.py <run>.tsv            every cast line in order: start, silence before it, fight or walk, zone
  tools/story495_tl.py --sum a=<glob> b=<glob>   the same, pooled per set of runs
  tools/story495_tl.py --walks a=<glob> b=<glob> every walk (no fight, no cutscene) of 15 s or more: its length, its longest
                                                 silence, and how much of the talk in it is story or the pair's own banter

An exchange is lines less than 2 s apart. STORY lines are the plot (Foreman notice, crew chatter, haul, outbound,
broadcast, the signal, Grudd); LANDMARK is banter; the rest is direction, tips and barks."""
import sys, os, glob, re, statistics as st
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
STORY = re.compile(r"^(s30_|sky_shard|sky_turbines_done|sky_dodger_up_2|sky_mast_dish|sky_yard_gate_clear_2|sp_gate_rumble|sp_gate_done|sp_drum_3|m22_mast_pa|yard_intro|crew bot)")
MARK = re.compile(r"^(banter_|intro_0|cs_intro_giz)")
_len = {}
def length(i):
    if i not in _len:
        _len[i] = 2.0
        for d in ("voice/v495", "voice_pilot", "voice"):
            for ext in ("ogg", "mp3"):
                p = os.path.join(ROOT, "audio", d, f"{i}.{ext}")
                if os.path.exists(p):
                    b = open(p, "rb").read()
                    if ext == "ogg":
                        k = b.rfind(b"OggS"); g = int.from_bytes(b[k + 6:k + 14], "little")
                        r = b.find(b"\x01vorbis"); rate = int.from_bytes(b[r + 12:r + 16], "little") if r > 0 else 48000
                        _len[i] = g / rate
                    return _len[i]
    return _len[i]

def read(path):
    lines, fights, zones, fight = [], [], [], None
    end = 0.0
    for r in open(path, encoding="utf8", errors="replace"):
        f = r.rstrip("\n").split("\t")
        if len(f) < 8 or f[0] == "t": continue
        t, kind, key, var, zone, ex = float(f[0]), f[1], f[2], f[3], f[6], f[7]
        end = t
        if kind == "state" and key == "fight":
            if var == "1": fight = t
            elif fight is not None: fights.append((fight, t)); fight = None
        elif kind == "state" and key == "zone": zones.append((t, var))
        elif kind == "voice": lines.append(dict(t=t, id=var, who=ex, zone=zone, pos=(float(f[4]), float(f[5]))))
    if fight is not None: fights.append((fight, end))
    for l in lines: l["end"] = l["t"] + length(l["id"]); l["fight"] = any(a <= l["t"] < b for a, b in fights)
    return lines, fights, zones, end

CAST = ("dodger", "vesk", "crew bot", "loudspeaker", "grudd")
def cast(lines): return [l for l in lines if l["who"].split(" ")[0] in ("dodger", "vesk", "crew", "loudspeaker", "grudd")]
def tag(i): return "STORY" if STORY.match(i) else "MARK" if MARK.match(i) else ""

def exchanges(lines):
    out = []
    for l in cast(lines):
        if out and l["t"] - out[-1][-1]["end"] < 2.0: out[-1].append(l)
        else: out.append([l])
    return out

def stats(path):
    lines, fights, zones, end = read(path)
    ex = exchanges(lines)
    walk = lambda a, b: sum(max(0, min(b, y) - max(a, x)) for x, y in fights)
    talk = sum(l["end"] - l["t"] for l in cast(lines))
    gaps = [(b[0]["t"] - a[-1]["end"], a[-1]["id"], b[0]["id"], a[-1]["zone"], walk(a[-1]["end"], b[0]["t"])) for a, b in zip(ex, ex[1:])]
    runs = [(sum(l["end"] - l["t"] for l in e), e[0]["id"], e[-1]["id"], len(e)) for e in ex]
    s = [l for l in cast(lines) if tag(l["id"]) == "STORY"]
    return dict(min=end / 60, lines=len(cast(lines)), talk=talk / end * 100, story=len({l["id"] for l in s}),
        story_fight=[l["id"] for l in s if l["fight"]], mark=len({l["id"] for l in cast(lines) if tag(l["id"]) == "MARK"}),
        long=[r for r in runs if r[0] > 14], gaps=[g for g in gaps if g[0] > 45])

PAIR = re.compile(r"^(l61_|sky_walk_|banter_|intro_0[56])")
def walks(path, least=15.0):
    """[zone, start, seconds, longest silence, cast lines, story or banter lines, their ids]"""
    lines, fights, zones, end = read(path)
    cuts, cut = [], None
    for r in open(path, encoding="utf8", errors="replace"):
        f = r.rstrip("\n").split("\t")
        if len(f) > 3 and f[1] == "state" and f[2] == "cut":
            if f[3] == "1": cut = float(f[0])
            elif cut is not None: cuts.append((cut, float(f[0]))); cut = None
    busy = sorted([(a, b) for a, b in fights + cuts if b - a > 1.0]) + [(end, end)]
    talk, out, at = cast(lines), [], 0.0
    for a, b in busy:
        if a - at >= least:
            ls = [l for l in talk if l["end"] > at and l["t"] < a]
            marks = [at] + [x for l in ls for x in (l["t"], l["end"])] + [a]
            quiet = max(marks[i + 1] - marks[i] for i in range(0, len(marks), 2))
            own = [l["id"] for l in ls if tag(l["id"]) or PAIR.match(l["id"])]
            zone = [z for t, z in zones if t <= at + 2.0]
            out.append([zone[-1] if zone else "-", at, a - at, quiet, len(ls), len(own), own])
        at = max(at, b)
    return out

def main():
    if sys.argv[1] == "--walks":
        for a in sys.argv[2:]:
            name, g = a.split("=", 1)
            tot = []
            for p in sorted(glob.glob(g)):
                print(f"{name} {os.path.basename(p)}")
                for z, t, d, q, n, o, ids in walks(p):
                    print(f"  {t:7.0f}  {z:<14} {d:4.0f} s  silence {q:3.0f} s  {n:2d} lines, {o} own  {' '.join(ids)}")
                    tot.append((d, q, o))
            if tot: print(f"{name}: {len(tot)} walks, {sum(d for d, _, _ in tot):.0f} s, silence over 20 s in {sum(q > 20 for _, q, _ in tot)}, "
                          f"longest {max(q for _, q, _ in tot):.0f} s, walks with nothing of their own {sum(o == 0 for _, _, o in tot)}")
        return
    if sys.argv[1] == "--sum":
        for a in sys.argv[2:]:
            name, g = a.split("=", 1)
            ss = [stats(p) for p in sorted(glob.glob(g))]
            m = lambda k, f=lambda v: v: st.mean(f(s[k]) for s in ss)
            print(f"{name}: {len(ss)} runs, {m('min'):.1f} min, {m('lines'):.0f} cast lines, talk {m('talk'):.0f}%, story ids {m('story'):.1f}, "
                  f"story lines in a fight {m('story_fight', len):.1f}, landmark lines {m('mark'):.1f}, exchanges > 14 s {m('long', len):.1f}, silences > 45 s {m('gaps', len):.1f}")
            for s in ss: print("   in fight:", s["story_fight"], "\n   long:", [(round(r[0]), r[1], r[2]) for r in s["long"]], "\n   silent:", [(round(g[0]), g[1], g[2], g[3]) for g in s["gaps"]])
        return
    lines, fights, zones, end = read(sys.argv[1])
    ev = [(l["t"], 1, l) for l in cast(lines)] + [(t, 0, f"== zone {z}") for t, z in zones] + [(a, 0, f"   -- fight {b - a:.0f} s") for a, b in fights]
    last = 0.0
    for t, k, l in sorted(ev, key=lambda e: (e[0], e[1])):
        if k == 0: print(f"{t:7.1f} {l}"); continue
        print(f"{t:7.1f} {t - last:+6.1f} {'F' if l['fight'] else ' '} {l['zone']:<13} {l['who']:<8} {l['id']:<24} {l['end'] - l['t']:4.1f} {tag(l['id'])}")
        last = l["end"]

main()
