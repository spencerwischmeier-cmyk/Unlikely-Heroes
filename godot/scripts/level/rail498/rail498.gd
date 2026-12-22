extends RefCounted
## rail498 (2026-12-22, `--no-rail498` turns it off): a deck railing that a rail runs right past. Riding the cableway backwards,
## the rail leaves the deck beside the end post of its railing, close enough for the camera's pivot to touch it: the boom shut
## from 4.2 m to 0.05 in a few frames and took a second to come back, with Vesk out of the picture meanwhile. The lens now goes
## past the railing with him: such a railing is left out of the boom's casts, and until the lens is past it the camera leans
## to the railing's open end and tilts down a touch, so it clears the post and the top bar instead of cutting through them.
## Which railings those are is worked out from the rail and the way he rides, once per ride. Camera only.
## Hooks: camera_rig.gd (both exclude lists, the pivot, the pitch), grind495.gd (it doesn't ease the boom in for these).
## Report: /mnt/project-files/manager/rail498/report.md.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-rail498")

const TOUCH := 0.35        # m the pivot's path comes to a railing for it to count
const LEAN := 0.35         # m the camera moves over to the open end, when it rides on the railing's side
const TILT := 0.13         # rad down, lifts the lens over the top bar
const LEAD := 5.0          # m of rail before the railing it starts
const TAIL := 5.0          # m after it: the lens trails him by the boom
const RATE := 9.0
const HOLD := 0.5          # s after he jumps off that the lens may still go past it

static var _rail = null
static var _dir := 0.0
static var _pass: Array = []      # [RID, rail offset where he passes it, side to lean to (+ right, 0 stay)]
static var _rids: Array[RID] = []
static var _off_t := 0.0          # s since he left the rail
static var _w := Vector2.ZERO     # lean m, tilt rad, eased

static func _p_at(r: Dictionary, u: float) -> Vector3:
	return r.path.to_global(r.curve.sample_baked(clampf(u, 0.0, r.length)))

## the railings the pivot touches on this rail, ridden this way
static func find(r: Dictionary, dir: float, shoulder: float) -> Array:
	var out: Array = []
	var r31: Node = Game.main.get_node_or_null("Rails31") if Game.main else null
	if r31 == null or not (r31.get("edges") is Dictionary): return out
	var spots: Array = []
	var u := 0.0
	while u <= r.length:
		var t := (_p_at(r, u + 0.3) - _p_at(r, u - 0.3)) * dir
		var right := Vector3(t.x, 0, t.z).normalized().cross(Vector3.UP)
		spots.append([u, _p_at(r, u) + Vector3(0, 1.55, 0) - right * shoulder, right])
		u += 0.25
	var reach := AABB(spots[0][1], Vector3.ZERO)
	for s in spots: reach = reach.expand(s[1])
	for id in preload("res://scripts/level/ride508/ride508.gd").near(r31.edges, reach.grow(TOUCH)):      # ride508: those the rail comes near
		var b = instance_from_id(id)
		if not (b is StaticBody3D) or not b.is_inside_tree() or not (b.collision_layer & 1): continue
		for c in b.get_children():
			if not (c is CollisionShape3D) or not (c.shape is BoxShape3D): continue
			var h: Vector3 = (c.shape as BoxShape3D).size * 0.5
			var inv: Transform3D = c.global_transform.affine_inverse()
			var best := TOUCH
			var hit: Array = []
			for s in spots:
				var l: Vector3 = inv * (s[1] as Vector3)
				var d := l.distance_to(l.clamp(-h, h))
				if d < best: best = d; hit = s
			if hit.is_empty(): continue
			# the railing's middle lies to his right: the open end is on his left, and the other way round
			var side := -signf((c.global_position - (hit[1] as Vector3)).dot(hit[2]))
			out.append([b.get_rid(), hit[0], side, best, c.global_position, h * 2.0])
	return out

static func _ride(p, shoulder: float) -> void:
	if is_same(_rail, p.rail) and _dir == p.rail_dir: return
	_rail = p.rail; _dir = p.rail_dir
	_pass = find(p.rail, p.rail_dir, shoulder)
	_rids.clear()
	for r in _pass: _rids.append(r[0])

static func passes(rid: RID) -> bool:
	return ON and _rids.has(rid)

## camera_rig.gd update, before the pivot is placed: (lean to the right in m, tilt in rad)
static func frame(cam, p, dt: float) -> Vector2:
	preload("res://scripts/level/ride508/ride508.gd").tick()
	if not ON: return Vector2.ZERO
	var to := Vector2.ZERO
	if p.riding:
		_off_t = 0.0
		_ride(p, cam.shoulder)
		if p.aim_hold <= 0.0 and cam.look_idle > 0.3:
			for r in _pass:
				var on: float = (p.rail_off - float(r[1])) * p.rail_dir      # m past it
				if on > -LEAD and on < TAIL: to = Vector2(LEAN * maxf(r[2], 0.0), -TILT)
	elif _rail != null:
		_off_t += dt
		if _off_t > HOLD: _rail = null; _pass.clear(); _rids.clear()
	_w = _w.lerp(to, 1.0 - exp(-RATE * dt))
	if to == Vector2.ZERO and _w.length() < 0.0005: _w = Vector2.ZERO
	return _w

## camera_rig.gd _boom_polish: both exclude lists
static func boom_ex(ex: Array[RID]) -> Array[RID]:
	if not ON or _rids.is_empty(): return ex
	var out: Array[RID] = ex.duplicate()
	out.append_array(_rids)
	return out
