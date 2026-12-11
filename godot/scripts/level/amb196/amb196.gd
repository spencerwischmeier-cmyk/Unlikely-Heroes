extends RefCounted
## amb196 (2026-12-10): ambient sound continuity for level 1. A walk of the story path (amb196_walk.gd) showed:
##  - the area beds (audio_director.gd, amb_<area>) faded out over only 22 m from an area's islands on a steep curve,
##    so the stretches between areas dropped 10-14 dB below the areas (docks -> terrace, gardens -> mast, mast ->
##    Crane Yard) and borders swapped beds fast;
##  - the beds dipped 3.7 dB in one frame when a fight started or ended;
##  - 12 looping files clicked or jumped in level where they wrap (route beds, cableway hum, gardens beds, crowd
##    walla, panic crowd, canvas wind, fish market, mast flag, ship idle): re-rendered in place with a 1-2 s
##    equal-power crossfade at the seam (art/amb196_loops.py), so they have no seam to hear. No new sounds.
## Here: `blend()` gives the area beds a wide, smooth crossfade (each bed fades over 40 m on a smoothstep, then the
## beds of the areas Vesk is not in are pulled down by how much weaker they are than the strongest, so inside an area
## its own bed still leads by ~15 dB while between areas the nearest beds overlap instead of leaving a hole);
## `quiet()` eases the fight dip in over ~1 s. The director calls both (one line each). `--no-amb196` turns them off
## (the re-rendered loop files stay).

const REACH := 40.0     # m from an area's islands until its bed is gone (was 22)
const DIP := 0.35       # how far the beds sit back in a fight (the director's own value)

static var _on := -1

static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("--no-amb196") else 1
	return _on == 1

## dist: area -> metres to that area's nearest island; writes area -> bed weight (0..1)
static func blend(weights: Dictionary, dist: Dictionary, areas) -> void:
	var raw := {}
	var top := 0.0
	for a in areas:
		var d: float = dist.get(a, INF)
		var r := 1.0 - smoothstep(0.0, REACH, d) if d < INF else 0.0
		raw[a] = r; top = maxf(top, r)
	for a in areas:
		var r: float = raw[a]
		weights[a] = r * pow(r / top, 2.0) if top > 0.0 else 0.0

## the fight dip, eased (kept on the director as a meta)
static func quiet(d: Node, combat: bool, dt: float) -> float:
	var want := DIP if combat else 0.0
	if not on(): return want
	var q: float = move_toward(float(d.get_meta("amb196_q", 0.0)), want, dt * DIP)
	d.set_meta("amb196_q", q)
	return q
