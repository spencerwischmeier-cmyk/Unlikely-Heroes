extends RefCounted
## fix343 (`--no-fix343` = off): beta pass 47 follow-ups.
##  1 HINT SIGN BACKSTOP (probe: fix343_signprobe.gd, `--fix343-sign-probe`; add --no-cam187 to see the backstop alone) (plaza fight, TWIN LINES board across the lens for 4 frames, ~0.3 s): the board is a cam187 unit (cam293), hidden
##    when 4+ of 15 rays hit it, but a live swing still showed it for 4 frames, and a unit that cam187 skips (its 10-unit cap, a hold that
##    ran out, the director a frame behind the lens) is shown whole. The Fix343Signs node (fix343_signs.gd, runs right after cam187) keeps
##    its own hold on every hint sign near the RENDERED lens (the interpolated camera, not the arm), cheap and independent of cam187:
##    a sign whose box is within 2 m of the lens and that one of 5 picture rays meets within 3 m is hidden at once (same counted hide /
##    show, so cam187 may hold it too) and shown again 0.5 s after it is clear. Camera code only; the sign, its Label3D (cam293 follows
##    the board) and zz_signs.gd are untouched.
##  2 BOSS ARENA BALE STACK: see tune() below (cam187 reads it). Probe: fix343_stackprobe.gd (`--fix343-stack-probe`, xvfb).
##  3 RESPAWN SPOT: fix343_spot.gd (`--fix343-spot-log`); probe fix343_spotprobe.gd (`--fix343-spot-probe`).
##  4 knock318 probe short mode: knock318_probe.gd header (`--knock318-quick`).
static var _on := -1
static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("--no-fix343") else 1
	return _on == 1

static func build(L: Node) -> void:
	var sp: Node = load("res://scripts/level/fix343/fix343_spot.gd").new(); sp.name = "Fix343Spot"; L.add_child(sp)
	if not preload("res://scripts/device.gd").phone():
		var s: Node = load("res://scripts/level/fix343/fix343_signs.gd").new(); s.name = "Fix343Signs"; L.add_child(s)

## 2  cam187._refresh: the bale stacks (cam220 / cam325 multimesh units merged by cam293.stack_mm: ~2.5 x 1.6 x 2.6 m) get a longer reach.
##    cam187 only counts a hit within REACH = 4.6 m, so a stack at 5-9 m that fills a third of the picture (beta pass 47: the arena's mid
##    distance, 4 of 851 frames) was never hidden. A stack is now seen out to REACH_STACK m (still only if it is nearer than Vesk) and
##    needs 4 of the 15 rays (about a quarter of the picture), like every unit. And when the boom is pulled in close to Vesk (1.7 m) the
##    reach used to shrink to his distance, so a stack 2 m beside the lens (6 rays) or the lens at a stack's edge was never hidden (the live
##    misses in the Crane Bot fight, seed 7, 35.8 s and 40.4 s): a stack now counts out to at least RMIN_STACK = 2.8 m.
const REACH_STACK := 9.0
const NEED_STACK := 4
const RMIN_STACK := 2.8     # beside the lens counts however near Vesk is: the live misses were a stack 2 m off the lens with Vesk 1.7 m away (reach was Vesk's distance - 0.3)
static func tune(units: Array) -> void:
	if not on(): return
	for u in units:
		if not u.has("mm") or u.has("reach"): continue
		var nm := String(u.name)
		if not (nm.begins_with("c220mm:") or nm.begins_with("back325:")): continue
		var b: AABB = u.box
		if b.size.y < 0.9 or b.size.x * b.size.z < 3.0: continue
		u.reach = REACH_STACK; u.near = REACH_STACK + 1.0; u.need = NEED_STACK; u.rmin = RMIN_STACK
