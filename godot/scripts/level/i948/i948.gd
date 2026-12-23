extends RefCounted
## i948 (PC only, `--no-i948` = off): running into loose things answers. Suitcases, duffel bags, cones, sacks, jars, baskets and small
## crates have no body of their own, so Vesk ran straight through about 170 of them on level 1 and nothing moved: i656 / i761 tip and hop
## them for shots, the wrench, dashes and hard landings only. Now they do the same, smaller, when he runs into them; the solid ones
## (carts, barrels, crate piles) when he runs at them, not when he runs along them. Once a touch. In fights only what he goes through.
## No colliders, cover, sounds or props are added. Report: /mnt/project-files/manager/i948/report.md.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-i948")
const RUN := 3.0              # m/s: slower than this he steps round things
const POWER := 0.45           # of a wrench hit
const I1067 := preload("res://scripts/level/i1067/i1067.gd")
const TOUCH := 0.3            # m from his middle to the thing: well inside his body, so what he passes beside stays still
const PUSH := 0.46            # the same for a solid thing, which stops him at his body's edge
const REACH := 6.0            # things further off are looked at again a quarter of a second later

static var _close: Array = []
static var _t := 0.0
static var _pv := Vector3.ZERO      # how fast he ran a moment ago (a solid thing has stopped him by the time he touches it)
static var hits := 0

## i656, each frame: `s` is its script, `pl` Vesk at `pp`
static func run(s: Node, pl: Node3D, pp: Vector3, dt: float, fight: bool) -> void:
	if not ON: return
	_t -= dt
	if _t <= 0.0:
		_t = 0.25; _close.clear()
		for e: Dictionary in s.near:
			if not e.w[0] in ["post", "line"] and (e.at as Vector3).distance_to(pp) < REACH + float(e.rad): _close.append(e)
	var v := Vector3(pl.velocity.x, 0, pl.velocity.z)
	_pv = v if v.length() > _pv.length() else _pv.lerp(v, 1.0 - exp(-8.0 * dt))
	if _close.is_empty() or not pl.grounded or pl.dash_t > 0.0: return
	var dead := not fight and I1067.ON and _pv.length() > RUN and v.length() < _pv.length() * 0.3      # i1067: stopped dead
	for e: Dictionary in _close:
		var d := INF
		if (e.at as Vector3).distance_to(pp) < float(e.rad) + 1.6:
			d = minf(s._dist(e, pp + Vector3(0, 0.5, 0)), s._dist(e, pp + Vector3(0, 0.9, 0)))      # (from 0.5 m up: what he stands on is not run into)
		if dead and d < I1067.WIDE and d > PUSH and not e.has("i948") and I1067.stops(pl, e, d):
			e.i948 = true; e.i1067 = true; hits += 1
			s._answer(e, _pv, POWER, (e.at as Vector3).lerp(pp + Vector3(0, 0.4, 0), 0.5)); continue
		if d > (I1067.WIDE if e.has("i1067") else PUSH + 0.1): e.erase("i948"); e.erase("i1067"); continue
		if e.has("i948") or _pv.length() < RUN: continue
		var to := Vector3(e.at.x - pp.x, 0, e.at.z - pp.z)
		if d > TOUCH and (fight or d > PUSH or v.length() > _pv.length() * 0.75 or to.normalized().dot(_pv.normalized()) < (0.2 if dead else 0.6)): continue
		e.i948 = true; hits += 1
		s._answer(e, _pv, POWER, (e.at as Vector3).lerp(pp + Vector3(0, 0.4, 0), 0.5))
