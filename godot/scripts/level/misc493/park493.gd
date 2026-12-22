extends RefCounted
## park493 (H300, health493 #9; test bot only, `--no-park493` = the old parking): `--story-auto --flow-pace` puts Vesk on
## the zone's goal and leaves him there for the whole fight / switches / set piece. Where the goal is next to a prop the
## story camera folds on it the whole time (health493: sp_lift low boom 19.9 %, yard_gate 35.8 % on the S30Outbound
## pile, yard_row 17.5 %), so those areas' camera numbers measure one parked view. Now, once he has stood within 1 m of
## one spot for PARK s in an active zone, the bot steps him to another open floor spot in the zone (same floor within
## 1.2 m, 3-9 m from the goal, nothing over his head, his capsule free, room round the camera's height), round the goal
## in turn. Only the test driver moves: nothing in the game changes, and story-auto's own steps (switches, bots, set
## piece finish) are untouched.
const PARK := 8.0
static var ON: bool = not OS.get_cmdline_user_args().has("--no-park493")
static var _at := Vector3.INF
static var _since := 0.0
static var _k := 0
static var stats := { moves = 0, none = 0 }

static func step(st, z: Dictionary, goal: Vector3, t: float) -> void:
	if not ON or Game.player == null or not st.active: _at = Vector3.INF; return
	var p: Vector3 = Game.player.global_position
	if _at == Vector3.INF or p.distance_to(_at) > 1.0: _at = p; _since = t; return
	if t - _since < PARK: return
	var to := _spot(z, goal, p)
	_since = t
	if to == Vector3.INF: stats.none += 1; return
	Game.player.global_position = to + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
	_at = Game.player.global_position
	stats.moves += 1
	if OS.get_cmdline_user_args().has("--flow-verbose"): print("[park493] %s: %s -> %s" % [z.id, p.snapped(Vector3.ONE * 0.1), to.snapped(Vector3.ONE * 0.1)])

static func _spot(z: Dictionary, goal: Vector3, p: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = (Game.level as Node3D).get_world_3d().direct_space_state
	var ex: Array = [Game.player.get_rid()]
	var r: Rect2 = z.rect
	for tries in 16:
		_k += 1
		var a := float(_k) * 2.39996        # golden angle: a new direction each time
		var rad := 3.0 + float((_k * 7) % 7)
		var c := goal + Vector3(cos(a), 0, sin(a)) * rad
		if not r.has_point(Vector2(c.x, c.z)) or c.distance_to(p) < 2.5: continue
		var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, goal.y + 1.2, c.z), Vector3(c.x, goal.y - 1.2, c.z), 1); q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty() or (h.normal as Vector3).y < 0.85: continue
		var f: Vector3 = h.position
		var up := PhysicsRayQueryParameters3D.create(f + Vector3(0, 0.1, 0), f + Vector3(0, 3.0, 0), 1); up.exclude = ex
		if not space.intersect_ray(up).is_empty(): continue
		if _hit(space, f + Vector3(0, 0.95, 0), 0.45, ex) or _hit(space, f + Vector3(0, 2.2, 0), 1.4, ex): continue
		return f
	return Vector3.INF

static func _hit(space: PhysicsDirectSpaceState3D, at: Vector3, r: float, ex: Array) -> bool:
	var sp := SphereShape3D.new(); sp.radius = r
	var pq := PhysicsShapeQueryParameters3D.new(); pq.shape = sp; pq.transform = Transform3D(Basis(), at); pq.collision_mask = 1; pq.exclude = ex
	return not space.intersect_shape(pq, 1).is_empty()
