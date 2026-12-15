extends Node
## drop458 probe (test tool). `--drop458-what=x,y,z;...` prints the level geometry around each spot once the level is built:
## every collision body whose shape box comes within 1.5 m (path, class, shape, box) and the visible meshes there.
## `--drop458-trace=x,z;...` (with reach418's drop sweep + --r418-near) prints every physics tick of each cell dropped
## within 1 m of those spots for its first 7 s: position, velocity, the down ray's hit (as combat's pickup code casts it).
var what: Array = []
var trace: Array = []
var _t := 0.0
var _done := false
var _seen := {}
var _from_t := 0.0   # `--d458-from=s`: trace only after s seconds

func _ready() -> void:
	process_physics_priority = 220
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--drop458-what="):
			for w in a.substr(15).split(";"):
				var c := w.split(","); what.append(Vector3(float(c[0]), float(c[1]), float(c[2])))
		elif a.begins_with("--d458-from="): _from_t = float(a.substr(12))
		elif a.begins_with("--drop458-trace="):
			for w in a.substr(16).split(";"):
				var c := w.split(","); trace.append(Vector2(float(c[0]), float(c[1])))

func _physics_process(dt: float) -> void:
	_t += dt
	if not _done and _t > 2.0 and not what.is_empty():
		_done = true
		for w in what: _dump(w)
	var cb = Game.combat
	if cb == null or trace.is_empty(): return
	var ss := (Game.player as Node3D).get_world_3d().direct_space_state
	for p in cb.pickups:
		if p.kind != "cell": continue
		var n: Node3D = p.node
		if not is_instance_valid(n): continue
		var id := n.get_instance_id()
		if not _seen.has(id):
			var s := n.global_position
			_seen[id] = trace.any(func(v): return Vector2(s.x, s.z).distance_to(v) < 1.2)
		if _seen[id] and float(p.t) > 7.0 and not p.has("_d458_end"):
			p["_d458_end"] = true
			print("[d458t] %d END t=%.3f pos=%s vel=%s frame=%d probe_t=%.2f" % [id % 100000, p.t, n.global_position, p.vel, Engine.get_physics_frames(), _t])
		if not _seen[id] or float(p.t) > 7.0 or float(p.t) < _from_t: continue
		var pos := n.global_position
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.3, 0), pos - Vector3(0, 0.12, 0)); q.collision_mask = 1
		var g := ss.intersect_ray(q)
		var q2 := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 3.0, 0), pos - Vector3(0, 6.0, 0)); q2.collision_mask = 1
		var g2 := ss.intersect_ray(q2)
		print("[d458t] %d f=%d t=%.3f pos=(%.2f, %.3f, %.2f) vel=(%.2f, %.2f, %.2f) ray=%s long=%s" % [id % 100000, Engine.get_physics_frames(), p.t, pos.x, pos.y, pos.z, p.vel.x, p.vel.y, p.vel.z,
			("%.3f %s" % [g.position.y, _name(g.collider)]) if g else "-", ("%.3f %s n=%s" % [g2.position.y, _name(g2.collider), g2.normal]) if g2 else "-"])

func _name(c) -> String:
	if c is Node: return "%s<%s>" % [(c as Node).get_path(), (c as Node).get_class()]
	return str(c)

func _dump(w: Vector3) -> void:
	print("[d458w] --- around ", w)
	var n := 0
	for b in _all(get_tree().root):
		if b is CollisionObject3D and ((b as CollisionObject3D).collision_layer & 1) != 0:
			for c in b.get_children():
				if c is CollisionShape3D and (c as CollisionShape3D).shape:
					var sh: Shape3D = (c as CollisionShape3D).shape
					var bx := AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
					if sh is BoxShape3D: bx = AABB(-(sh as BoxShape3D).size * 0.5, (sh as BoxShape3D).size)
					elif sh is ConcavePolygonShape3D or sh is ConvexPolygonShape3D:
						var pts: PackedVector3Array = (sh as ConcavePolygonShape3D).get_faces() if sh is ConcavePolygonShape3D else (sh as ConvexPolygonShape3D).points
						if pts.size() > 0:
							bx = AABB(pts[0], Vector3.ZERO)
							for pt in pts: bx = bx.expand(pt)
					var wb: AABB = (c as Node3D).global_transform * bx
					if wb.grow(1.5).has_point(w):
						n += 1
						print("[d458w] body %s shape %s box %s..%s" % [_name(b), sh.get_class(), wb.position, wb.end])
	for m in _all(get_tree().root):
		if m is MeshInstance3D and (m as MeshInstance3D).mesh and (m as MeshInstance3D).is_visible_in_tree():
			var wb: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
			if wb.size.length() < 40.0 and wb.grow(1.0).has_point(w):
				print("[d458w] mesh %s (%s) box %s..%s" % [(m as Node).get_path(), (m as MeshInstance3D).mesh.resource_path, wb.position, wb.end])
	print("[d458w] %d bodies" % n)

func _all(r: Node) -> Array:
	var out: Array = []
	var st: Array = [r]
	while not st.is_empty():
		var x: Node = st.pop_back()
		out.append(x)
		for c in x.get_children(): st.append(c)
	return out
