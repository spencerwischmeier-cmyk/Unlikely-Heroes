extends Node
## g658, test only: `--g658-walls=<file>`: for each lamp in g658.gd the nearest DRAWN wall close to it (colliders won't do: the level's
## invisible edge guards stand in front of half the lanterns), and how far each floor pool is from the drawn floor. Prints the WALLS table
## for g658.gd to <file> and quits. Under xvfb GL, with --no-batch --draw309-pc --g658-force.
const G := preload("res://scripts/level/g658/g658.gd")
var _tm := {}
var _near: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	var out := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g658-walls="): out = a.substr(13)
	var t := 0.0
	while t < 32.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var all := []
	for g in Game.main.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree(): continue
		if g is MeshInstance3D and g.mesh != null and g.skin == null: all.append([g.mesh, g.global_transform])
		elif g is MultiMeshInstance3D and g.multimesh != null and g.multimesh.mesh != null:
			var c: int = g.multimesh.instance_count if g.multimesh.visible_instance_count < 0 else g.multimesh.visible_instance_count
			for i in c: all.append([g.multimesh.mesh, g.global_transform * g.multimesh.get_instance_transform(i)])
	for e in all: e.append(e[1] * (e[0] as Mesh).get_aabb())
	var f := FileAccess.open(out, FileAccess.WRITE)
	var n := 0
	for i in G.LAMPS.size():
		var l: Array = G.LAMPS[i]; var p := Vector3(l[0], l[1], l[2])
		_pick(all, p, 1.8)
		var best := {}; var bd := G.MAX_WALL
		for k in 16:
			var d := Vector3(cos(k * TAU / 16), 0, sin(k * TAU / 16))
			var h := _hit(p + d * 0.2, d, bd - 0.2)
			if h.is_empty() or absf(h.n.y) > 0.2 or h.n.dot(-d) < 0.6: continue
			var x: Vector3 = Vector3.UP.cross(h.n).normalized(); var ok := 0
			for o in [x * 0.4, x * -0.4, Vector3.UP * 0.35, Vector3.UP * -0.4, x * 0.3 + Vector3.UP * -0.3, x * -0.3 + Vector3.UP * -0.3]:
				var s := _hit(h.p + h.n * 0.12 + o, -h.n, 0.24)
				if not s.is_empty() and s.n.dot(h.n) > 0.9: ok += 1
			if ok >= 5: bd = p.distance_to(h.p); best = h
		if not best.is_empty():
			var q: Vector3 = p - best.n * (p - best.p).dot(best.n)
			f.store_line("\t[%d, %.2f, %.2f, %.2f, %.3f, %.3f]," % [i, q.x, q.y, q.z, best.n.x, best.n.z]); n += 1
	f.close()
	print("[g658-walls] %d of %d lamps have a drawn wall within %.1f m" % [n, G.LAMPS.size(), G.MAX_WALL])
	var pools := Game.level.find_child("G658Pools", true, false); var bad := 0
	for d in pools.get_children():
		if d.basis.y.normalized().y < 0.9: continue
		_pick(all, d.position, 0.6); var lo := 0
		for o in [Vector3.ZERO, Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0, 0, 0.5), Vector3(0, 0, -0.5)]:
			if _hit(d.position + o + Vector3(0, 0.08, 0), Vector3.DOWN, 0.16).is_empty(): lo += 1
		if lo >= 3: bad += 1; print("[g658-walls] no drawn floor in the pool at %.1v" % d.position)
	print("[g658-walls] floor pools off the drawn floor: %d" % bad)
	get_tree().quit()

func _pick(all: Array, p: Vector3, r: float) -> void:
	_near = []
	for e in all: if (e[2] as AABB).grow(r).has_point(p): _near.append(e)

func _hit(a: Vector3, d: Vector3, far: float) -> Dictionary:
	var best := {}
	for e in _near:
		if not (e[2] as AABB).grow(0.01).intersects_segment(a, a + d * far): continue
		var id: int = e[0].get_instance_id()
		if not _tm.has(id): _tm[id] = (e[0] as Mesh).generate_triangle_mesh()
		if _tm[id] == null or is_zero_approx(e[1].basis.determinant()): continue
		var inv: Transform3D = (e[1] as Transform3D).affine_inverse()
		var h: Dictionary = _tm[id].intersect_segment(inv * a, inv * (a + d * far))
		if h.is_empty(): continue
		var q: Vector3 = e[1] * (h.position as Vector3); var l := a.distance_to(q)
		if l < far:
			var n: Vector3 = (inv.basis.transposed() * (h.normal as Vector3)).normalized()
			far = l; best = { p = q, n = n if n.dot(d) < 0.0 else -n }
	return best
