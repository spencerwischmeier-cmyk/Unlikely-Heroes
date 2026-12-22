extends RefCounted
## cam496 (`--no-cam496` = off; PC / web, the phone build is not touched): second round on the follow camera in tight places.
##  1. body414's "after a drop the boom comes straight back out" (drop_ease) counted its 1.5 s on the wall clock. A pause, a hitch
##     or a test stepping the rig itself made it any number of camera frames long. now() is the rig's own clock. And with the pivot
##     already against (or in) a solid its clear check sees nothing, so it pushed the lens out through it: blind() stops that.
const Device := preload("res://scripts/device.gd")
const C495 := preload("res://scripts/level/cam495/cam495.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam496") and not Device.phone()

## seconds the rig has been stepped (call once per rig step)
static func now(rig: Node3D, dt: float) -> float:
	if not ON: return Time.get_ticks_msec() * 0.001
	var t: float = float(rig.get_meta(&"c496_t", 0.0)) + dt
	rig.set_meta(&"c496_t", t)
	return t

## the boom's casts start in contact: they report a clear way whatever is there
static func blind(rig: Node3D) -> bool:
	return ON and not C495._touch(rig, rig.pitch_node.global_position, 0.16).is_empty()

## 2. A quick turn that brings a wall behind the lens. cam495 eased the boom's wanted length to the wall with a spring: it saw the wall
##    0.4 s early and then did the whole way in five or six frames (0.35 m each), or was still on its way when the wall got there.
##    ahead() now asks, for each moment of the next half second, how fast the boom must come in to be short enough by then, and come_in()
##    holds that speed: the same way in, spread over the time there is.
const TIMES := [0.08, 0.17, 0.28, 0.42, 0.6]
const EARLY := 0.01          # s: there this much before the wall is
const LAZY := 4.0            # m/s: a need slower than this can wait
const SOON := 0.08          # s: a wall further off than this may still slip by (the slide off it grows meanwhile): no faster than CALM for it
const CALM := 11.5          # m/s
const SLACK := 0.1          # m: camera_rig's own stop has this much left over
const ACC := 400.0           # m/s^2
const YAW_F := 40.0          # 1/s: the turn speed used here (camera_rig's own, 12/s, is 0.08 s late: half the way to a close wall)
const EASY := 10.0           # m/s: the wide early probe may not pull faster than this (or than the wall needs)
static var _need := 0.0      # m/s this tick (0 = no wall coming)
static var _plan := false    # the last tick moved by plan
static var _yr := 0.0
static var _yp := NAN
static var _ls: Array = []
static var _v_dbg := OS.get_cmdline_user_args().has("--cam495-trace")

static func ahead(rig: Node3D, from: Vector3, dir: Vector3, want: float, dt: float) -> float:
	if not ON or not C495.F_AHEAD: return C495.ahead(rig, from, dir, want, dt)
	_need = 0.0
	var pt: float = rig.pitch_node.rotation.x
	if not is_nan(C495._pp) and dt > 0.0: C495._pr = lerpf(C495._pr, clampf((pt - C495._pp) / dt, -6.0, 6.0), 1.0 - exp(-12.0 * dt))
	C495._pp = pt
	if not is_nan(_yp) and dt > 0.0: _yr = lerpf(_yr, clampf(angle_difference(_yp, rig.yaw) / dt, -9.0, 9.0), 1.0 - exp(-YAW_F * dt))
	_yp = rig.yaw
	var yr := _yr if absf(_yr) > 0.6 else 0.0
	var pr := C495._pr if C495._pr > 0.3 else 0.0        # looking up swings the boom down into kerbs, crates, deck rails
	var t = rig.get("target")
	if t == null or C495._swinging(rig): return want
	var len: float = rig._boom_len
	if yr != 0.0 or pr != 0.0:
		var axis := Vector3(t.global_position.x, from.y, t.global_position.z)
		var right: Vector3 = rig.pitch_node.global_basis.x
		var free_t := 0.0; var first := true
		for s in TIMES:
			var l := _at(rig, t, from, axis, dir, right, yr, pr, pt, s, want) + SLACK
			if _v_dbg: _ls.append(snappedf(l, 0.1))
			if l >= len: free_t = s; continue
			var tt: float = s
			if first:
				# when the wall gets there, not just before which look: the speed then stays even all the way in
				first = false
				for i in 2:
					var m := (free_t + tt) * 0.5
					var lm := _at(rig, t, from, axis, dir, right, yr, pr, pt, m, want) + SLACK
					if lm < (len + l) * 0.5: tt = m; l = minf(l, lm)
					else: free_t = m
			var v := (len - l) / maxf(tt - EARLY, 0.03)
			_need = maxf(_need, v if tt < SOON else minf(v, CALM))
	if _v_dbg: rig.set_meta(&"d495", "yr %.2f need %.1f v %.1f sl %s l %s" % [yr, _need, rig._boom_v, C495._sl.snapped(Vector3.ONE * 0.01), _ls]); _ls.clear()
	if _need < LAZY: _need = 0.0
	return minf(want, len - 0.06) if _need > 0.0 or (_plan and rig._boom_v < -1.5) else want

## how long the boom can be `s` seconds from now at this turn
static func _at(rig: Node3D, t: Node3D, from: Vector3, axis: Vector3, dir: Vector3, right: Vector3, yr: float, pr: float, pt: float, s: float, want: float) -> float:
	var a := clampf(yr * s, -1.6, 1.6)
	# (the shoulder turns with the view; the slide off a wall does not)
	var f := from if yr == 0.0 else C495.clear(rig, t.global_position, axis + (from - axis - C495._sl).rotated(Vector3.UP, a) + C495._sl)
	var d := dir if pr == 0.0 else dir.rotated(right, minf(pr * minf(s, 0.18), maxf(0.55 - pt, 0.0)))
	var r := C495._cast(rig, f, d.rotated(Vector3.UP, a) * want, 0.16)
	return want if r.size() == 0 or r[0] >= 1.0 else maxf(want * r[0] - 0.1, 0.05)

## the boom's way in: Vector2(length, speed)
static func come_in(rig: Node3D, want_len: float, w: float, dt: float) -> Vector2:
	var len: float = rig._boom_len; var v: float = rig._boom_v
	if not ON or not C495.F_AHEAD or C495._swinging(rig): return rig._spring(Vector2(len, v), want_len, C495.in_rate(w), dt)
	var by_plan := _need > 0.0 or (_plan and v < -1.5)
	var sp: Vector2 = rig._spring(Vector2(len, v), want_len, w, dt) if not by_plan or want_len < len - 0.061 else Vector2(len, 0.0)
	_plan = by_plan
	if not by_plan: return sp
	var lim := -maxf(_need, EASY)
	if sp.y < lim or sp.x < len + lim * dt: sp = Vector2(len + lim * dt, lim)
	var pv := move_toward(v, -_need, ACC * dt)
	return Vector2(maxf(minf(sp.x, len + pv * dt), 0.05), minf(sp.y, pv))
