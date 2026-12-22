extends RefCounted
## cam495 (`--no-cam495` = off; PC / web, the phone build is not touched): the follow camera in tight places (alleys, corners, under
## awnings, beside big props). Measured with cam495_log.gd's tour of 242 tight spots. What it showed, and what is done here
## (all called from camera_rig.gd, one line each; nothing here runs while he swings, swing380 / swing471 own that):
##  1. WALL BESIDE HIM. The pivot hangs over his shoulder, so with a wall on that side it sat right against it: the boom's cast started
##     in contact and the boom went 4 m -> 0.1 m in ONE frame, even with the view running along the wall. clear() keeps the pivot
##     CLEAR m off walls, and slide() moves it a little away from a wall the boom would graze (the view direction never changes, the
##     framing moves over, at most SLIDE_MAX off his middle), so the lens keeps its distance.
##  2. TURNING INTO A WALL. The rig's wide early-warning probe (1.1 m) starts inside a wall that close and sees nothing, so nothing
##     eased. ahead() casts the thin probe where the turn will have taken the boom in 0.1-0.4 s; the boom is already coming in.
##  3. COMING BACK OUT. From a fully folded boom it took about 1.5 s to see him again after the wall was gone. While it is
##     shorter than SHORT and has room, it starts after a shorter beat and moves faster (out()).
##  4. HALF-HIDDEN IS FINE. A low piece across the chest line alone (head in clear view) pulled the lens to 0.7 m, which took him out
##     of the picture altogether; with one line clear the lens now stays OCCL_MIN out (one_line()).
##  5. LOOKING UP. cam220's boom cap (the lens off the floor) switched on at a fixed pitch: 4 m -> 2.3 m in a frame or two, and the
##     same jump back out. cap_ease() slides between the two; cam285's floor holds the lens up meanwhile, from the pitch where it starts to matter.
const Device := preload("res://scripts/device.gd")
const O637 := preload("res://scripts/level/o637/o637.gd")   # o637: each ball size keeps its query, the skip list is handed over only when it changed
const P498 := preload("res://scripts/level/phys498/phys498.gd")
const CLEAR := 0.34          # under his capsule's 0.38: a pivot on his own axis always has it
const NEED := 2.6            # a boom this long needs no help
const GLANCE := 0.55         # sine of the steepest angle into a wall a slide can help with (about 33 deg)
const SLIDE_MAX := 1.0
const SLIDE_RATE := 10.0
const AHEAD_V := 6.5         # m/s: how fast the boom may come in for a wall the turn is bringing
const SHORT := 2.2
const CAP_IN := 9.0          # m/s
const CAP_OUT := 7.0
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam495") and not Device.phone()
static var _off := OS.get_cmdline_user_args()
static var F_SLIDE := ON and not _off.has("--cam495-no-slide")       # (dev: one part at a time)
static var F_AHEAD := ON and not _off.has("--cam495-no-ahead")
static var F_OUT := ON and not _off.has("--cam495-no-out")
static var F_CAP := ON and not _off.has("--cam495-no-cap")
static var _q := PhysicsShapeQueryParameters3D.new()
static var _s := SphereShape3D.new()
static var _sl := Vector3.ZERO
static var _cap := INF
static var _rig_id := 0

static func _swinging(rig: Node3D) -> bool:
	if rig._calm: return false      # o637: asked once a tick
	var t = rig.get("target")
	if t == null or not ("swing_hook" in t): return false
	if t.swing_hook != null: return true
	return float(Engine.get_physics_frames() - int(rig.get_meta(&"s471_sw", -100000))) / Engine.physics_ticks_per_second < 0.35

## o637: a ball size's own query, with the list it was last given
class Ball:
	var q := PhysicsShapeQueryParameters3D.new()
	var ex: Array[RID] = []      # the list itself ...
	var had: Array[RID] = []     # ... and what was in it
	var refills := -1
	func _init(r: float) -> void:
		var s := SphereShape3D.new(); s.radius = r
		q.shape = s; q.collision_mask = 1; q.margin = 0.0
	func skip(to: Array[RID]) -> void:
		if is_same(to, ex) and refills == P498.refills: return
		ex = to; refills = P498.refills
		if to != had: q.exclude = to; had = to.duplicate()
static var _balls := {}            # radius -> Ball, for _cast
static var _rests := {}            # radius -> Ball, for _touch

static func _ball(of: Dictionary, r: float, rig: Node3D) -> PhysicsShapeQueryParameters3D:
	var b: Ball = of.get(r)
	if b == null: b = Ball.new(r); of[r] = b
	b.skip(rig._ex)
	return b.q

## how far a ball of radius r gets from `from` along `mv` (0..1)
static func _cast(rig: Node3D, from: Vector3, mv: Vector3, r: float) -> PackedFloat32Array:
	if O637.ON:
		var q := _ball(_balls, r, rig)
		q.transform = Transform3D(Basis(), from); q.motion = mv
		var got := rig.get_world_3d().direct_space_state.cast_motion(q)
		if O637.CHECK:
			var was := _cast_old(rig, from, mv, r)
			O637.note("cast", INF if was.size() != got.size() else (0.0 if was.size() == 0 else absf(was[0] - got[0]) * mv.length()))
		return got
	return _cast_old(rig, from, mv, r)

static func _cast_old(rig: Node3D, from: Vector3, mv: Vector3, r: float) -> PackedFloat32Array:
	_s.radius = r
	_q.shape = _s; _q.collision_mask = 1; _q.exclude = rig._ex; _q.margin = 0.0
	_q.transform = Transform3D(Basis(), from); _q.motion = mv
	return rig.get_world_3d().direct_space_state.cast_motion(_q)

## the wall a ball at `at` touches: { point, normal } or {}
static func _touch(rig: Node3D, at: Vector3, r: float) -> Dictionary:
	if O637.ON:
		var q := _ball(_rests, r, rig)
		q.transform = Transform3D(Basis(), at)
		var got := rig.get_world_3d().direct_space_state.get_rest_info(q)
		if O637.CHECK:
			var was := _touch_old(rig, at, r)
			O637.note("touch", INF if was.is_empty() != got.is_empty() else (0.0 if was.is_empty() else (was.point as Vector3).distance_to(got.point)),
				0.0 if was.is_empty() or got.is_empty() else rad_to_deg((was.normal as Vector3).angle_to(got.normal)))
		return got
	return _touch_old(rig, at, r)

static func _touch_old(rig: Node3D, at: Vector3, r: float) -> Dictionary:
	_s.radius = r
	_q.shape = _s; _q.collision_mask = 1; _q.exclude = rig._ex; _q.margin = 0.0
	_q.transform = Transform3D(Basis(), at); _q.motion = Vector3.ZERO
	return rig.get_world_3d().direct_space_state.get_rest_info(_q)

## 1a. the pivot (after the rig's own limiters), pushed level off a wall it is closer to than CLEAR
static func clear(rig: Node3D, pos: Vector3, g: Vector3) -> Vector3:
	return g if _swinging(rig) else clear_on(rig, pos, g)

## clear() for a caller that has just asked whether he swings
static func clear_on(rig: Node3D, pos: Vector3, g: Vector3) -> Vector3:
	if not F_SLIDE or rig._ex_n < 0: return g
	var out := g
	for i in 2:
		var h := _touch(rig, out, CLEAR)
		if h.is_empty(): return out
		var n := Vector3(h.normal.x, 0.0, h.normal.z)
		if n.length() < 0.5: return out            # a floor or a ceiling: not ours
		n = n.normalized()
		var push := CLEAR - (out - (h.point as Vector3)).dot(n)
		if push <= 0.001: return out
		var to := out + n * minf(push, CLEAR)
		# never further from his middle than it was, plus a hair (a gap narrower than two clearances: leave it)
		if Vector2(to.x - pos.x, to.z - pos.z).length() > maxf(Vector2(out.x - pos.x, out.z - pos.z).length(), 0.1) + 0.05: return out
		out = to
	return out

## 1b. added to the pivot's target each tick: the way off a wall the boom grazes, now or where the turn is taking it
static func slide(rig: Node3D, pos: Vector3, tgt: Vector3, dt: float) -> Vector3:
	if not F_SLIDE or rig._ex_n < 0: return Vector3.ZERO
	if rig.get_instance_id() != _rig_id: _rig_id = rig.get_instance_id(); _sl = Vector3.ZERO; _cap = INF
	var to := Vector3.ZERO
	if not _swinging(rig):
		var axis := Vector3(pos.x, tgt.y, pos.z)
		var dir: Vector3 = rig.pitch_node.global_basis.z
		var yr: float = rig._yaw_rate
		for t in ([0.0, 0.12, 0.25] if absf(yr) > 0.6 else [0.0]):
			var a := clampf(yr * t, -0.9, 0.9)
			var d := dir.rotated(Vector3.UP, a)
			var from := clear_on(rig, pos, axis + (tgt - axis).rotated(Vector3.UP, a))
			var s := _slide_for(rig, axis, from, d)
			if s.length() > to.length(): to = s
	_sl = _sl.lerp(to, 1.0 - exp(-SLIDE_RATE * dt))
	if _sl.length() < 0.002: _sl = Vector3.ZERO
	return _sl

static func _slide_for(rig: Node3D, axis: Vector3, from: Vector3, d: Vector3) -> Vector3:
	var r := _cast(rig, from, d * NEED, 0.16)
	if r.size() < 2 or r[0] >= 1.0: return Vector3.ZERO
	var h := _touch(rig, from + d * NEED * r[1], 0.18)
	if h.is_empty(): return Vector3.ZERO
	var n := Vector3(h.normal.x, 0.0, h.normal.z)
	if n.length() < 0.7: return Vector3.ZERO
	n = n.normalized()
	var k := -d.dot(n)
	if k < 0.02 or k > GLANCE: return Vector3.ZERO        # away from it, or it is behind the lens: no slide helps
	var s := n * ((1.0 - r[0]) * NEED * k + 0.06)
	# no further than SLIDE_MAX off his middle, nor into what is on the other side
	var off := Vector3(from.x - axis.x, 0, from.z - axis.z)
	var along := off.dot(n)
	s = n * minf(s.length(), maxf(SLIDE_MAX - along, 0.0))
	var c := _cast(rig, from, s, 0.3)
	if c.size() > 0: s *= c[0]
	if s.length() < 0.05: return Vector3.ZERO
	# worth it only if the boom really gets longer there (another wall may be right behind this one)
	var r2 := _cast(rig, from + s, d * NEED, 0.16)
	if r2.size() == 0 or (r2[0] - r[0]) * NEED < 0.3: return Vector3.ZERO
	return s

## 2. how long the boom will be able to be a moment from now, at this turn (camera_rig's wanted length only eases to it)
static var _pr := 0.0           # smoothed pitch speed (rad/s)
static var _pp := NAN
static func ahead(rig: Node3D, from: Vector3, dir: Vector3, want: float, dt: float) -> float:
	if not F_AHEAD: return want
	var pt: float = rig.pitch_node.rotation.x
	if not is_nan(_pp) and dt > 0.0: _pr = lerpf(_pr, clampf((pt - _pp) / dt, -6.0, 6.0), 1.0 - exp(-12.0 * dt))
	_pp = pt
	var yr: float = rig._yaw_rate if absf(rig._yaw_rate) > 0.6 else 0.0
	var pr := _pr if _pr > 0.3 else 0.0        # looking up swings the boom down into kerbs, crates, deck rails (looking down lifts it clear)
	if (yr == 0.0 and pr == 0.0) or _swinging(rig): return want
	var t = rig.get("target")
	if t == null: return want
	var axis := Vector3(t.global_position.x, from.y, t.global_position.z)
	var right: Vector3 = rig.pitch_node.global_basis.x
	var best := want
	for s in [0.1, 0.2, 0.3, 0.42]:
		var a := clampf(yr * s, -1.6, 1.6)
		var f := from if yr == 0.0 else clear_on(rig, t.global_position, axis + (from - axis).rotated(Vector3.UP, a))
		var d := dir if pr == 0.0 else dir.rotated(right, minf(pr * minf(s, 0.18), maxf(0.55 - pt, 0.0)))
		var r := _cast(rig, f, d.rotated(Vector3.UP, a) * want, 0.16)
		if r.size() > 0: best = minf(best, want * r[0] - 0.1 + (s - 0.1) * AHEAD_V)      # (further off in time: it may still be that much longer now)
	return maxf(best, 0.3)

## the rate the wanted length is eased to while the view turns (camera_rig's spring)
static func in_rate(w: float) -> float:
	return maxf(w, 18.0) if F_AHEAD and (w > 9.0 or _pr > 0.3) else w

## the inward speed (m/s) the boom keeps after its hard stop: the old 20 carried it 0.2 m past what was needed
static func hit_v(rig: Node3D) -> float:
	return -20.0 if not F_AHEAD or _swinging(rig) else -4.0

## 3. the way back out: Vector3(beat s, spring rate, top speed m/s)
static func out(rig: Node3D, want_len: float) -> Vector3:
	if not F_OUT or rig._boom_len > SHORT or want_len < rig._boom_len + 0.6 or _swinging(rig): return Vector3(0.25, 3.4, 4.0)
	return Vector3(0.1, 6.5, 7.0)

## 4. a sight line blocked while the other one is clear: how close the lens may be pulled for it
static func one_line(rig: Node3D, near: float, far: float) -> float:
	if not F_OUT or _swinging(rig): return near
	return far if minf(rig._sight.x, rig._sight.y) < 0.0 else near

## 5. cam220's cap, eased: `before` the boom without it, `capped` with it
static func cap_ease(rig: Node3D, before: float, capped: float, dt: float) -> float:
	if not F_CAP or _swinging(rig): _cap = INF; return capped
	if capped >= before - 0.001:
		if _cap >= before: _cap = INF; return before
		_cap += CAP_OUT * dt
		return minf(before, _cap)
	if _cap == INF or _cap > before: _cap = before
	_cap = move_toward(_cap, capped, (CAP_IN if capped < _cap else CAP_OUT) * dt)
	return _cap

## cam285: the sine of the pitch its lens floor starts at (0.15: where a full boom first reaches it, so nothing jumps there)
static func floor_from(rig: Node3D) -> float:
	return 0.15 if F_CAP and not _swinging(rig) else 0.2
