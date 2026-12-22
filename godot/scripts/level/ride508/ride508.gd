extends RefCounted
## ride508 (`--no-ride508` = off, `--ride508-check` compares with the full search): stutters while Vesk rides.
##   RAILINGS  the rail camera looked through every edge railing of the level (rails31's list, all their shapes) for the few
##             beside the rail: once as a ride began (rail498) and eight times a second on it (grind495). The railings'
##             boxes are kept now, so only those that can be in reach are looked at, by the same code as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-ride508")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--ride508-check")
static var checks := {}            # what -> [checks, differences]

static func count(what: String, same: bool) -> void:
	if checks.is_empty(): (Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(func(): print("[ride508-check] ", checks))
	var c: Array = checks.get_or_add(what, [0, 0])
	c[0] += 1
	if not same: c[1] += 1; print("[ride508-check] differs: ", what)

# ------------------------------------------------------------------ RAILINGS
const PER_TICK := 40               # railings a tick, while the list is made
const SLACK := 0.5                 # m
static var _src: Dictionary = {}   # the list the boxes were made from
static var _n := -1                # and how long it was
static var _ids: Array = []        # its railings, in its order
static var _at := 0
static var _kept: Array = []       # [id, box round its shapes; no size: it can move, always looked at]

static func _edges() -> Dictionary:
	var r31: Node = Game.main.get_node_or_null("Rails31") if Game.main else null
	return r31.edges if r31 and r31.get("edges") is Dictionary else {}

static func _more(edges: Dictionary, n: int) -> void:
	if not is_same(edges, _src) or edges.size() != _n:
		_src = edges; _n = edges.size(); _ids = edges.keys(); _at = 0; _kept = []
	var to := mini(_at + n, _ids.size())
	while _at < to:
		var id: int = _ids[_at]
		_at += 1
		var b = instance_from_id(id)
		if not (b is StaticBody3D): continue
		var box := AABB()
		if not (b is AnimatableBody3D) and b.is_inside_tree():
			for c in b.get_children():
				if not (c is CollisionShape3D) or not (c.shape is BoxShape3D): continue
				var s: Vector3 = (c.shape as BoxShape3D).size
				var cb: AABB = c.global_transform * AABB(s * -0.5, s)
				box = cb if box.size == Vector3.ZERO else box.merge(cb)
		_kept.append([id, box])

## camera_rig.gd, every tick (through rail498): a few railings more, so the first ride finds the list whole
static func tick() -> void:
	if not ON or (_at > 0 and _at >= _ids.size() and Engine.get_physics_frames() % 30 != 0): return     # (whole: looks for a new list 4 times a second)
	var e := _edges()
	if not e.is_empty() and (_at < _ids.size() or e.size() != _n or not is_same(e, _src)): _more(e, PER_TICK)

## the railings of `edges` with a shape that may touch `reach`, in their own order
static func near(edges: Dictionary, reach: AABB) -> Array:
	if not ON: return edges.keys()
	_more(edges, edges.size())
	var out: Array = []
	var r := reach.grow(SLACK)
	for k in _kept:
		var box: AABB = k[1]
		if box.size == Vector3.ZERO or r.intersects(box): out.append(k[0])
	if CHECK: count("railings", _missed(edges, reach, out) == 0)
	return out

## check: railings left out though a shape of theirs, where it is now, touches `reach`
static func _missed(edges: Dictionary, reach: AABB, got: Array) -> int:
	var n := 0
	for id in edges:
		if got.has(id): continue
		var b = instance_from_id(id)
		if not (b is StaticBody3D) or not b.is_inside_tree() or not (b.collision_layer & 1): continue
		for c in b.get_children():
			if not (c is CollisionShape3D) or not (c.shape is BoxShape3D): continue
			var s: Vector3 = (c.shape as BoxShape3D).size
			if reach.intersects(c.global_transform * AABB(s * -0.5, s)): n += 1
	return n
