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

## on a rail (and for a moment after it) the view is turned by grind495 / rail498, which bring the boom in for what the rail passes:
## the plan above took that turn for a wall about to hit and pulled the lens 1 m in one frame (plaza rail 4). There cam495's way stays.
const RAIL_HOLD := 0.5       # s
static var _rail := 0.0

static func ahead(rig: Node3D, from: Vector3, dir: Vector3, want: float, dt: float) -> float:
	if ON:
		var p = rig.get("target")
		_rail = RAIL_HOLD if p != null and p.get("riding") == true else maxf(_rail - dt, 0.0)
		if _rail > 0.0: _need = 0.0; _plan = false; _yp = NAN; _yr = 0.0
	if not ON or not C495.F_AHEAD or _rail > 0.0: return C495.ahead(rig, from, dir, want, dt)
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
	var mv := _going(t, dir) if yr == 0.0 and pr == 0.0 else Vector3.ZERO
	if yr != 0.0 or pr != 0.0 or mv != Vector3.ZERO:
		var axis := Vector3(t.global_position.x, from.y, t.global_position.z)
		var right: Vector3 = rig.pitch_node.global_basis.x
		var free_t := 0.0; var first := true
		for s in TIMES:
			var l := _at(rig, t, from, axis, dir, right, yr, pr, pt, s, want, mv) + SLACK
			if _v_dbg: _ls.append(snappedf(l, 0.1))
			if l >= len: free_t = s; continue
			var tt: float = s
			if first:
				# when the wall gets there, not just before which look: the speed then stays even all the way in
				first = false
				for i in 2:
					var m := (free_t + tt) * 0.5
					var lm := _at(rig, t, from, axis, dir, right, yr, pr, pt, m, want, mv) + SLACK
					if lm < (len + l) * 0.5: tt = m; l = minf(l, lm)
					else: free_t = m
			var v := (len - l) / maxf(tt - EARLY, 0.03)
			_need = maxf(_need, v if tt < SOON else minf(v, CALM))
	if _v_dbg: rig.set_meta(&"d495", "yr %.2f need %.1f v %.1f sl %s side %.1f %s l %s" % [yr, _need, rig._boom_v, C495._sl.snapped(Vector3.ONE * 0.01), _sx, _sd.snapped(Vector3.ONE * 0.01), _ls]); _ls.clear()
	if _need < LAZY: _need = 0.0
	return minf(want, len - 0.06) if _need > 0.0 or (_plan and rig._boom_v < -1.5) else want

## t712 (`--no-t712` = off): the same plan for a post or a corner he walks past. camera_rig's wide probe (1.1 m) used to see it 0.3 s early;
##    since cam98 a thinner one (0.55 m) decides close up, so a solid post 2 m behind him was seen 0.1 s before the boom touched it and
##    the lens jumped 1.6 m in one frame. While the wide probe touches something and he moves across the view, look along his way.
const MOVING := 1.0          # m/s across the view
static var F_PASS := ON and not OS.get_cmdline_user_args().has("--no-t712")
static var near := false     # the wide probe touches something this tick (camera_rig.gd)

static func _going(t: Node3D, dir: Vector3) -> Vector3:
	if not F_PASS or not near: return Vector3.ZERO
	var v: Vector3 = t.velocity; v.y = 0.0
	var back := Vector3(dir.x, 0.0, dir.z).normalized()
	v -= back * v.dot(back)
	return v if v.length() > MOVING else Vector3.ZERO

## how long the boom can be `s` seconds from now at this turn
static func _at(rig: Node3D, t: Node3D, from: Vector3, axis: Vector3, dir: Vector3, right: Vector3, yr: float, pr: float, pt: float, s: float, want: float, mv := Vector3.ZERO) -> float:
	var a := clampf(yr * s, -1.6, 1.6)
	# (the shoulder turns with the view; the slide off a wall does not)
	var f := from if yr == 0.0 else C495.clear_on(rig, t.global_position, axis + (from - axis - C495._sl - _sd).rotated(Vector3.UP, a) + C495._sl + _sd)
	if mv != Vector3.ZERO: f = from + mv * s
	var d := dir if pr == 0.0 else dir.rotated(right, minf(pr * minf(s, 0.18), maxf(0.55 - pt, 0.0)))
	var r := C495._cast(rig, f, d.rotated(Vector3.UP, a) * want, 0.16)
	return want if r.size() == 0 or r[0] >= 1.0 else maxf(want * r[0] - 0.1, 0.05)

## the boom's way in: Vector2(length, speed)
static func come_in(rig: Node3D, want_len: float, w: float, dt: float) -> Vector2:
	var len: float = rig._boom_len; var v: float = rig._boom_v
	if not ON or not C495.F_AHEAD or _rail > 0.0 or C495._swinging(rig): return rig._spring(Vector2(len, v), want_len, C495.in_rate(w), dt)
	var by_plan := _need > 0.0 or (_plan and v < -1.5)
	var sp: Vector2 = rig._spring(Vector2(len, v), want_len, w, dt) if not by_plan or want_len < len - 0.061 else Vector2(len, 0.0)
	_plan = by_plan
	if not by_plan: return sp
	var lim := -maxf(_need, EASY)
	if sp.y < lim or sp.x < len + lim * dt: sp = Vector2(len + lim * dt, lim)
	var pv := move_toward(v, -_need, ACC * dt)
	return Vector2(maxf(minf(sp.x, len + pv * dt), 0.05), minf(sp.y, pv))

## 3. A high wall right behind him, at an angle to the view: on the shoulder that leans into the wall the boom has 0.1-0.8 m and he is
##    out of the picture. Out to the side that runs away from the wall it has 1 m or more, so once the view rests there the pivot
##    moves over (the view direction, and so his aim, never changes). Square on to the wall there is no such place: any lens in front of
##    the wall is beside him, and he would be 8-32 deg outside the picture (cam496_walls.gd); there the near fade stays the answer.
const SIDE_MAX := 1.4        # m: only where the boom is shorter than this and his chest is out of the picture; let go once it is
const SIDE_IN := 0.12        #    this far (m, at his distance) inside the picture from the plain shoulder
const SIDE_X := [0.7, 0.8, 0.9, 1.0, 1.1]
const SIDE_V := 4.5          # m/s
const SIDE_YR := 1.2         # rad/s: not in a turn
static var F_SIDE := ON and not OS.get_cmdline_user_args().has("--cam496-no-side")
static var _sd := Vector3.ZERO
static var _sd_to := Vector3.ZERO
static var _sx := 0.0        # the side taken (local x, m; 0 = none)
static var _st := 0
static var _slate := 0.0
static var _sno := 0.0
static var _rig_id := 0

## added to the pivot's target each tick, after cam495's slide
static func side(rig: Node3D, pos: Vector3, tgt: Vector3, dt: float) -> Vector3:
	if not F_SIDE or not C495.F_SLIDE or rig._ex_n < 0: return Vector3.ZERO
	if rig.get_instance_id() != _rig_id: _rig_id = rig.get_instance_id(); _sd = Vector3.ZERO; _sd_to = Vector3.ZERO; _sx = 0.0; _yp = NAN; _yr = 0.0
	_st += 1
	if C495._swinging(rig) or absf(_yr) > SIDE_YR: _sx = 0.0; _sd_to = Vector3.ZERO
	elif _st % 4 == 0: _sd_to = Vector3.ZERO if _sno > 0.0 else _side_for(rig, pos, tgt)
	# it can't get there (something in between): leave it for a while
	_sno = maxf(_sno - dt, 0.0)
	_slate = _slate + dt if _sx != 0.0 and _sd_to.distance_to(_sd) < 0.05 and (rig.global_position - tgt - _sd).length() > 0.3 else 0.0
	if _slate > 0.25: _slate = 0.0; _sno = 1.5; _sx = 0.0; _sd_to = Vector3.ZERO
	if _sd_to == Vector3.ZERO and _sd == Vector3.ZERO: return _sd
	_sd = _sd.move_toward(_sd_to, minf(SIDE_V, 1.0 + 9.0 * _sd.distance_to(_sd_to)) * dt)
	return _sd

static func _side_for(rig: Node3D, pos: Vector3, tgt: Vector3) -> Vector3:
	var axis := Vector3(pos.x, tgt.y, pos.z)
	var dir: Vector3 = rig.pitch_node.global_basis.z
	var chest := pos + Vector3(0, 1.0, 0)
	var from := C495.clear(rig, pos, tgt)
	var base := _free(rig, from, dir)
	if base > SIDE_MAX or _inside(rig, from + dir * base, chest) > (0.0 if _sx == 0.0 else SIDE_IN): _sx = 0.0; return Vector3.ZERO
	var bx := Vector3(dir.z, 0, -dir.x).normalized()
	var best := 0.0; var bestx := 0.0
	for sg in [1.0, -1.0]:
		for x in SIDE_X:
			var mv: Vector3 = bx * (x * sg)
			var c := C495._cast(rig, axis, mv, C495.CLEAR + 0.01)       # (narrower: clear() would push it back, and it would shiver there)
			if c.size() == 0 or c[0] < 1.0: break
			var lens := axis + mv + dir * _free(rig, axis + mv, dir)
			var score := _inside(rig, lens, chest)
			if score <= 0.0: continue
			var see := C495._cast(rig, chest, lens - chest, 0.05)
			if see.size() == 0 or see[0] < 1.0: continue
			if signf(_sx) == sg: score += 0.15
			if score > best: best = score; bestx = x * sg
	_sx = bestx
	return Vector3.ZERO if bestx == 0.0 else axis + bx * bestx - tgt

## how far (m, at its own distance) a point is inside the picture's edges; negative = outside
static func _inside(rig: Node3D, lens: Vector3, p: Vector3) -> float:
	var v: Vector3 = (rig.pitch_node as Node3D).global_basis.orthonormalized().inverse() * (p - lens)
	var tv := tan(deg_to_rad(float(rig.camera.fov)) * 0.5)
	return minf(-v.z * tv * 16.0 / 9.0 - absf(v.x), -v.z * tv - absf(v.y))

static func _free(rig: Node3D, from: Vector3, dir: Vector3) -> float:
	var r := C495._cast(rig, from, dir * C495.NEED, 0.16)
	return C495.NEED * (r[0] if r.size() > 0 else 1.0) - 0.1
