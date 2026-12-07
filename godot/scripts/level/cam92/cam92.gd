extends RefCounted
## cam92: the follow camera and scenery (off with `--no-cam92`; `--cam92-test` checks it, scripts/level/cam92/cam92_test.gd).
## Used by scripts/camera_rig.gd. The beta playthrough showed the camera blocked by walls, market stalls and plants in the
## Junkyard and Dock Plaza fights, and pointing at the sky once the Plaza was cleared.
##  - SMALL SCENERY (a stall, a planter, a crate stack, a lamp post, a low wall) never pushes the boom in: every ~0.2 s the
##    solid bodies near the pivot are sorted once (cached by body, from the physics server's own shape data, no node access)
##    into "walls" (big: the boom still pulls in, smoothly, as before) and "props" (small or thin, the boom ignores them)
##  - a prop that stands between the lens and Vesk is hidden (at most 8 at once, after a
##    dwell of ~0.1 s so a prop the view just brushes past doesn't flicker; the compatibility renderer has no instance
##    transparency) and comes back as soon as the view is clear; the line is checked 20 times a second
##  - nothing is allocated per frame: the lists, the queries and the per-prop mesh lists are cached
const R := 7.5
var base_n := -1
var merged: Array[RID] = []
var _props: Dictionary = {}          # RID -> bool (true: prop), filled as bodies are met
var _meshes: Dictionary = {}         # RID -> Array of GeometryInstance3D (cached) for props that got in the way
var _q := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
var _rq := PhysicsRayQueryParameters3D.new()
var _fx: Array[RID] = []
var _t := 0.0
var _ft := 0.0
var _act: Array = []                 # active fades: { rid, ms, k, hold }
var _ent: Dictionary = {}            # RID -> the fade entry (alive for the whole run, reused)
var _hs := 0
var stats := {props = 0, walls = 0, faded = 0}

func _init() -> void:
	_ball.radius = R
	_q.shape = _ball; _q.collision_mask = 1;
	_rq.collision_mask = 1

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-cam92")

## the exclude list the boom and sight lines use: `base` (Vesk, bots) plus every small prop near the pivot
func excl(dt: float, rig: Node3D, base: Array[RID]) -> Array[RID]:
	_t -= dt
	if _t > 0.0 and base_n == base.size(): return merged
	_t = 0.2; base_n = base.size()
	_q.transform = Transform3D(Basis(), rig.pitch_node.global_position)
	_q.exclude = base
	var hits := rig.get_world_3d().direct_space_state.intersect_shape(_q, 64)
	merged.clear()
	merged.append_array(base)
	_budget = 6
	for h in hits:
		var rid: RID = h.rid
		if is_prop(rid, h.collider): merged.append(rid)
	return merged

var _budget := 6

## small or thin static scenery whose looks can be hidden (cached): a prop is never solid to the camera.
## A body not yet sorted counts as a wall for now (a few new bodies are sorted per refresh).
func is_prop(rid: RID, node: Object) -> bool:
	if _props.has(rid): return _props[rid]
	if _budget <= 0: return false
	_budget -= 1
	var r := _classify(rid)
	if r:
		var ms := _find(node)
		if ms.is_empty(): r = false
		else: _ent[rid] = {ms = ms, k = 0.0, hold = 0.0, on = false}
	_props[rid] = r
	if r: stats.props += 1
	else: stats.walls += 1
	return r

## the meshes that draw this body: its own, or (a model holder / a stall group) its siblings'; none for a body in a big
## shared group (a batched multimesh can't be hidden one piece at a time)
func _find(node: Object) -> Array:
	var ms: Array = []
	if not (node is Node3D): return ms
	var nd := node as Node3D
	_collect(nd, ms, 0)
	if ms.is_empty():
		var p := nd.get_parent()
		if p is GeometryInstance3D: ms.append(p)
		elif p is Node3D and p.get_child_count() <= 12:
			var c := nd.global_position
			for ch in p.get_children():
				if ch != nd: _collect(ch, ms, 0)
			for i in range(ms.size() - 1, -1, -1):
				var g := ms[i] as GeometryInstance3D
				if g.global_position.distance_to(c) > 4.0 or g.get_aabb().size.length() > 8.0: ms.remove_at(i)
	return ms

## put every prop back (tests)
func reset() -> void:
	for e in _ent.values():
		for m in e.ms:
			if is_instance_valid(m): (m as Node3D).visible = true
	_act.clear()

func _collect(n: Node, out: Array, depth: int) -> void:
	if out.size() >= 24: return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null: out.append(n)
	if depth < 3:
		for ch in n.get_children(): _collect(ch, out, depth + 1)

func _classify(rid: RID) -> bool:
	var ps := PhysicsServer3D
	if ps.body_get_mode(rid) != PhysicsServer3D.BODY_MODE_STATIC: return false
	var n := ps.body_get_shape_count(rid)
	if n == 0 or n > 6: return false
	var bt: Transform3D = ps.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
	var lo := Vector3(INF, INF, INF); var hi := -lo
	for i in n:
		var sh := ps.body_get_shape(rid, i)
		var he := Vector3.ZERO
		var d = ps.shape_get_data(sh)
		match ps.shape_get_type(sh):
			PhysicsServer3D.SHAPE_BOX: he = d
			PhysicsServer3D.SHAPE_SPHERE: he = Vector3(d, d, d)
			PhysicsServer3D.SHAPE_CYLINDER: he = Vector3(d.radius, d.height * 0.5, d.radius)
			PhysicsServer3D.SHAPE_CAPSULE: he = Vector3(d.radius, d.height * 0.5, d.radius)
			_: return false
		var st: Transform3D = bt * ps.body_get_shape_transform(rid, i)
		var b := st.basis
		var w := Vector3(absf(b.x.x) * he.x + absf(b.y.x) * he.y + absf(b.z.x) * he.z,
			absf(b.x.y) * he.x + absf(b.y.y) * he.y + absf(b.z.y) * he.z,
			absf(b.x.z) * he.x + absf(b.y.z) * he.y + absf(b.z.z) * he.z)
		lo = lo.min(st.origin - w); hi = hi.max(st.origin + w)
	var s := hi - lo
	var horiz := maxf(s.x, s.z); var thin := minf(s.x, s.z)
	if horiz <= 3.4 and s.y <= 4.0: return true       # a stall, a planter, a crate stack, a barrel
	if s.x <= 0.6 and s.z <= 0.6 and s.y <= 9.0: return true   # a lamp post or a pole
	if s.y <= 1.4 and thin <= 0.8 and horiz <= 12.0: return true   # a low wall or kerb
	return false

## 20 times a second: props between the lens and Vesk's chest / head fade out, the rest fade back
func fade(dt: float, rig: Node3D, target: Node3D) -> void:
	_ft -= dt
	if _ft <= 0.0:
		_ft = 0.05
		_hs = 1 - _hs
		var from: Vector3 = rig.camera.global_position
		var to: Vector3 = target.global_position + Vector3(0, 1.0 if _hs == 0 else 1.6, 0)
		var space := rig.get_world_3d().direct_space_state
		_budget = 4
		_fx.clear(); _fx.append(target.get_rid())      # (breakable crates and barrels fade too; a bot in the way just ends the check)
		_rq.from = from; _rq.to = to
		for i in 4:
			_rq.exclude = _fx
			var h := space.intersect_ray(_rq)
			if h.is_empty(): break
			var rid: RID = h.rid
			if not is_prop(rid, h.collider): break
			_want(rid)
			_fx.append(rid)
	# ease every active fade (a handful at most)
	var i := _act.size() - 1
	while i >= 0:
		var e: Dictionary = _act[i]
		e.hold -= dt
		var goal := 0.8 if e.hold > 0.0 else 0.0
		e.k = lerpf(e.k, goal, 1.0 - exp(-(9.0 if goal > e.k else 5.0) * dt))
		var gone: bool = goal == 0.0 and e.k < 0.02
		if gone: e.k = 0.0
		for m in e.ms: if is_instance_valid(m): (m as Node3D).visible = not (e.k > 0.4)
		if gone:
			e.on = false
			_act[i] = _act[_act.size() - 1]; _act.pop_back()
		i -= 1
	stats.faded = _act.size()

func _want(rid: RID) -> void:
	var e: Dictionary = _ent[rid]
	e.hold = 0.35
	if e.on or _act.size() >= 8: return
	e.on = true
	_act.append(e)
