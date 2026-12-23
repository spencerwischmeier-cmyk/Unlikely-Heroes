extends RefCounted
## swing471 (`--no-swing471` = off): the camera through the low part of a swing's first arc (k ~0.34-0.38).
## Measured (swing380 probe, traced frame by frame): on the first hook of the mast, docks and gardens chains the arc dips
## Vesk 3-4 m under the edge of the deck he swung off. The rig's pivot trails him (it follows at rate 13 plus the shoulder
## offset, about 1.6 m behind) and sits up over the deck. The frame his head goes under the deck edge, feel18's _safe_pivot
## casts from his head to that trailing pivot, the cast starts under the deck lip and hits it, and the pivot is cut to his head's
## x/z in ONE frame: a 2 m sideways pivot jump. The boom cast from the new spot then meets the lip (boom 1.2 -> 0.05-0.11 m),
## so the lens moves 1.5-2 m in that one frame (the k 0.36 snaps). swing380's ease_boom already eases the boom length and the
## pivot's drop; the sideways cut was not eased.
## Four parts, all only while he swings and HOLD s after (camera_rig: 3 one-line hooks; plus the swing463 cap factor):
##  1. pivot(): the pivot's offset from Vesk may change by at most OFF_EASE m/s, so a sideways cut slides over ~0.15 s instead of
##     one frame (if the eased spot is inside something, the limiter's own answer is taken as before).
##  2. _under(): a pivot pressed against a ceiling (the docks cargo lift's underside) is put CEIL_GAP under it, so the boom runs
##     under the lip instead of starting inside it.
##  3. follow(): the height follow tracks his body both ways (the jump follow left the pivot 2.5-3 m over him on the way down).
##  4. boom_out(): once the lip / pier face is passed, the boom comes back out at OUT_EASE m/s (not 4 m/s after a 0.25 s beat).
## The level, its colliders and the cam187 hide units are untouched; yaw, pitch and aim are never touched.
const F852 := preload("res://scripts/level/f852/f852.gd")
const HOLD := 0.3
const OFF_EASE := 12.0
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing471")
static var _q: PhysicsShapeQueryParameters3D = null

## pos: Vesk's position; g: this frame's pivot after camera_rig's limiters. Returns the pivot to use.
static func pivot(rig: Node3D, pos: Vector3, g: Vector3, dt: float) -> Vector3:
	if not ON: return g
	var t = rig.get("target")
	if t == null or not ("swing_hook" in t): return g
	var f := Engine.get_physics_frames()
	if t.swing_hook != null: rig.set_meta(&"s471_sw", f)
	var since := float(f - int(rig.get_meta(&"s471_sw", -100000))) / Engine.physics_ticks_per_second
	var has_prev := rig.has_meta(&"s471_off")
	var prev_off: Vector3 = rig.get_meta(&"s471_off", Vector3.ZERO)
	var out := g
	if since <= HOLD and has_prev:
		var off := Vector3(g.x - pos.x, 0, g.z - pos.z)
		var d := off - prev_off
		var mx := OFF_EASE * dt
		if d.length() > mx:
			var eased := prev_off + d.normalized() * mx
			var cand := Vector3(pos.x + eased.x, g.y, pos.z + eased.z)
			# (judged at the height the pivot will really have: swing380's ease_boom holds its drop to 12 m/s after this)
			var y_use := maxf(g.y, rig.global_position.y - F852.rate(rig) * dt) if preload("res://scripts/level/swing380/swing380.gd").ON else g.y
			if _clear(rig, Vector3(cand.x, y_use, cand.z)): out = cand
			else: out = F852.cut(pos + prev_off, preload("res://scripts/level/snap485/snap485.gd").hold(rig, cand, g, y_use, dt), dt)   # f852: never the whole cut in one tick; snap485: slide past the edge before dropping
	rig.set_meta(&"s471_off", Vector3(out.x - pos.x, 0, out.z - pos.z))
	if since <= HOLD: out = _under(rig, pos, out)
	return out

## ---- a lip right above the pivot ----
## Through the docks swing the arc takes him under the Pier C cargo lift's deck (its underside 5.4 m). _safe_pivot casts up from
## his head and leaves the pivot pressed against that underside, the boom's cast then starts touching it and gives 0.05 m, and
## swing380's ease_boom holds the drawn pivot up over the lift: the lens sits over the deck while he is under it (the ~0.2 s the
## lip "fills the view"). Here a pivot with a ceiling within CEIL_GAP above it is put CEIL_GAP under that ceiling (never under
## his head + 0.3), so the boom runs under the lip, and swing380's pivot hold is told the pivot is down there (its drop ease is
## kept: at most DROP m/s, so the move is still smooth on screen).
const CEIL_GAP := 0.6
const DROP := 24.0
static var _cq: PhysicsShapeQueryParameters3D = null
static func _under(rig: Node3D, pos: Vector3, g: Vector3) -> Vector3:
	if _cq == null:
		_cq = PhysicsShapeQueryParameters3D.new(); _cq.collision_mask = 1
		var s := SphereShape3D.new(); s.radius = 0.16; _cq.shape = s
	var ex = rig.get("_ex")
	if ex != null: _cq.exclude = ex
	_cq.transform = Transform3D(Basis(), g); _cq.motion = Vector3(0, CEIL_GAP, 0)
	var ss: PhysicsDirectSpaceState3D = rig.get_world_3d().direct_space_state
	var r: PackedFloat32Array = ss.cast_motion(_cq)
	if r.size() < 2 or r[1] >= 1.0: return g
	_cq.transform = Transform3D(Basis(), g + Vector3(0, CEIL_GAP * r[1], 0))
	var ri: Dictionary = ss.get_rest_info(_cq)
	if ri.is_empty() or (ri.normal as Vector3).y > -0.7: return g   # a ceiling, not a wall or a post
	var y := maxf(g.y + CEIL_GAP * r[0] - CEIL_GAP, pos.y + 0.3 + 1.0)
	if y >= g.y: return g
	# swing380 holds the drawn pivot's drop to 12 m/s from what it stored: let it come down at DROP m/s here
	if rig.has_meta(&"s380_piv"):
		var dt := rig.get_physics_process_delta_time()
		rig.set_meta(&"s380_piv", minf(float(rig.get_meta(&"s380_piv")), maxf(y, float(rig.get_meta(&"s380_piv")) - DROP * dt) + 12.0 * dt))
	return Vector3(g.x, y, g.z)

## the eased pivot spot is not inside a solid (the same probe radius idea as the boom casts)
static func _clear(rig: Node3D, at: Vector3) -> bool:
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new(); _q.collision_mask = 1
		var s := SphereShape3D.new(); s.radius = 0.2; _q.shape = s
	_q.transform = Transform3D(Basis(), at)
	var ex = rig.get("_ex")
	if ex != null: _q.exclude = ex
	return rig.get_world_3d().direct_space_state.intersect_shape(_q, 1).is_empty()

## ---- height follow (camera_rig, 1 line after climbcam370's follow) ----
## The rig's air follow is built for jumps: it holds the view until he is well under it and rises at rate 3, so through a
## swing's arc the pivot sits 2.5-3 m over him on the way down (the lens up over the deck he left, him below the frame) and
## 3 m under him on the way up. While he swings (and HOLD s after) it follows his body both ways at FOLLOW_RATE instead.
const FOLLOW_RATE := 12.0
static func follow(rig: Node3D, p, pos: Vector3, foot: float, rate: float) -> Vector2:
	if not ON or not ("swing_hook" in p): return Vector2(foot, rate)
	var since := float(Engine.get_physics_frames() - int(rig.get_meta(&"s471_sw", -100000))) / Engine.physics_ticks_per_second
	if p.swing_hook == null and since > HOLD: return Vector2(foot, rate)
	return Vector2(pos.y, maxf(rate, FOLLOW_RATE))

## ---- the boom coming back out (camera_rig, 1 line after swing380's ease_boom) ----
## Once the lip or the pier face is passed the boom's cast is clear again, but the rig lets it out only after a 0.25 s clear beat
## and at most 4 m/s (cam110, for walking past walls), so through the rest of the arc the lens stays in his back (boom 0.05-0.5 m
## until k ~0.75, him out of the frame). While he swings (and HOLD s after) a clear boom comes back out at OUT_EASE m/s, up to
## the length it had when the swing began (never longer), never past what its own cast allows.
const OUT_EASE := 10.0
static var _bq: PhysicsShapeQueryParameters3D = null
static func boom_out(rig: Node3D, len: float, dt: float) -> float:
	if not ON: return len
	var t = rig.get("target")
	if t == null or not ("swing_hook" in t): return len
	var since := float(Engine.get_physics_frames() - int(rig.get_meta(&"s471_sw", -100000))) / Engine.physics_ticks_per_second
	if since > HOLD:
		rig.set_meta(&"s471_pre", len)   # the boom outside a swing: what a swing may come back out to
		return len
	var raw: float = rig.get("_boom_len")
	var top: float = rig.get_meta(&"s471_pre", len)
	if raw >= top - 0.02: return len
	if _bq == null:
		_bq = PhysicsShapeQueryParameters3D.new(); _bq.collision_mask = 1
	_bq.shape = rig.get("_probe")
	var ex = rig.get("_ex")
	if ex != null: _bq.exclude = ex
	var pn: Node3D = rig.get("pitch_node")
	_bq.transform = Transform3D(Basis(), pn.global_position); _bq.motion = pn.global_basis.z * top
	var r: PackedFloat32Array = rig.get_world_3d().direct_space_state.cast_motion(_bq)
	var free := top * (r[0] if r.size() > 0 else 1.0) - 0.1
	if free <= raw + 0.02: return len
	var nb := minf(free, raw + OUT_EASE * dt)
	rig.set("_boom_len", nb); rig.set("_boom_v", 0.0)
	var out := maxf(len, nb)
	if rig.has_meta(&"s380_boom"): rig.set_meta(&"s380_boom", out)
	return out
