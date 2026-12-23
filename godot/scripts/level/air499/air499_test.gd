extends Node
## air499 checks (dev; --no-title --no-bots --no-cutscenes --no-capture --save=x).
##   `--air499-test`: every area has its birds; they keep clear of colliders, fly339's map and every drawn mesh, change spots,
##       face the wind, climb in a fight, do nothing far off; the far flocks took the new shader and stay clear of the map.
##   `--air499-cost`: script time a frame in each area and in the plaza.
##   `--air499-shots=<prefix>` (xvfb, gl_compatibility, --fixed-fps 30, --draw309-pc): stills.
const F := preload("res://scripts/level/flake265/flake265.gd")
const SPOTS := { "Gardens": "gardens", "Mast": "gallery", "Yard": "yard_row" }
var A: Node3D
var L
var _fails := 0
var _prefix := ""
var _box := SphereShape3D.new()
var _q := PhysicsShapeQueryParameters3D.new()

func _check(n: String, ok: bool) -> void:
	print("[air499-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _frames(n: int) -> void:
	for i in n:
		if not await F.frame(self): return

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--air499-shots="): _prefix = a.substr(15)
	if _prefix != "": get_viewport().disable_3d = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	A = L.get_node_or_null("Air499")
	if A == null: print("[air499-test] FAIL air499 is off"); get_tree().quit(1); return
	for i in 4000:
		if not A.is_physics_processing(): break
		await _frames(1)
	var args := OS.get_cmdline_user_args()
	if _prefix != "": await _shots()
	elif args.has("--air499-cost"): await _cost()
	else: await _test()
	get_tree().quit(1 if _fails > 0 else 0)

func _hold(nm: String) -> Vector3:
	var c: Vector2 = (L.islands[nm] as Rect2).get_center()
	var p := Vector3(c.x, float(L.heights.get(nm, 0.0)) + 0.1, c.y)
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
	Game.cam.snap(pl)
	return p

## every drawn mesh near the area that a bird could be inside of (moving ones too: read again at each look)
func _drawn(box: AABB) -> Array:
	var out := []
	for m: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.is_visible_in_tree(): continue
		var b := m.global_transform * m.mesh.get_aabb()
		if b.get_shortest_axis_size() > 0.4 and b.get_longest_axis_size() < 60.0 and b.get_longest_axis_size() > 1.0 and b.intersects(box): out.append(m)
	return out

## is p on or inside what is drawn: a triangle within half a metre, or a surface close by on all six sides
var _faces := {}
func _touch(m: MeshInstance3D, p: Vector3) -> bool:
	var id := m.get_instance_id()
	if not _faces.has(id): _faces[id] = m.mesh.get_faces()
	var f: PackedVector3Array = _faces[id]
	var q := m.global_transform.affine_inverse() * p
	var d := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]
	var best := [INF, INF, INF, INF, INF, INF]
	for i in range(0, f.size(), 3):
		if AABB(f[i], Vector3.ZERO).expand(f[i + 1]).expand(f[i + 2]).grow(4.0).has_point(q):
			for k in 6:
				var h = Geometry3D.segment_intersects_triangle(q, q + d[k] * 4.0, f[i], f[i + 1], f[i + 2])
				if h != null: best[k] = minf(best[k], q.distance_to(h))
	return best.min() < 0.5 or best.max() < 4.0

func _test() -> void:
	_check("three areas built: %s" % [A.areas.map(func(a): return [a.nm, a.spots.size(), a.birds.size()])], A.areas.size() == 3 and A.areas.all(func(a): return a.birds.size() == A.N))
	# flock588 draws the far flocks with its own shader (it glides and banks by itself), so there is none left for air499 to change
	var own: bool = preload("res://scripts/level/flock588/flock588.gd").on()
	_check("far flocks: %s" % ("drawn by flock588" if own else "%d shaders changed" % A.stats.far), A.stats.far == 0 if own else A.stats.far >= 1)
	_q.shape = _box; _box.radius = 0.5; _q.collision_mask = 1
	for a in A.areas:
		if a.birds.is_empty(): continue
		_hold(SPOTS[a.nm]); await _frames(60)
		var box := AABB(a.spots[0], Vector3.ZERO)
		for p in a.spots: box = box.expand(p)
		var meshes := _drawn(box.grow(8.0))
		var hits := {}; var trips := 0; var to: Array = a.birds.map(func(b): return b.to); var into := 0.0; var n := 0; var top := 0.0
		# t685: the yard's birds find a clear way only about every 10 s, so 1500 frames (about 50 s) had 2 trips now and then. Up to
		# 120 s of their own clock for the same three trips; every look at the birds counts for the other checks too.
		var from: float = A._t
		for i in 12000:
			if i >= 1500 and (trips >= 3 or A._t - from > 120.0): break
			await _frames(1)
			for k in a.birds.size():
				var b = a.birds[k]
				if b.to != to[k]: trips += 1; to[k] = b.to
				top = maxf(top, b.vel.length())
				if b.vel.length() < 1.2: into += Vector2(-sin(b.yaw), -cos(b.yaw)).dot(-A._wd); n += 1
				if i % 10 != k: continue
				_q.transform.origin = b.pos
				for h in L.get_world_3d().direct_space_state.intersect_shape(_q, 2): hits["body " + str((h.collider as Node).get_path()).right(70)] = b.pos.snapped(Vector3.ONE * 0.1)
				if A.A._seen_at(b.pos, 0.0): hits["map"] = b.pos.snapped(Vector3.ONE * 0.1)
				elif A.A._seen_at(b.pos, 0.3): print("[air499-test] note: within 0.3 m of one of the map's cells at ", b.pos)
				if i % 50 == k:
					for m in meshes:
						if is_instance_valid(m) and m.is_visible_in_tree() and (m.global_transform * m.mesh.get_aabb()).has_point(b.pos) and _touch(m, b.pos): hits["drawn " + str(m.get_path()).right(70)] = b.pos.snapped(Vector3.ONE * 0.1)
		_check("%s: birds keep clear (%d meshes looked at) %s" % [a.nm, meshes.size(), hits], hits.is_empty())
		_check("%s: %d trips in %.0f s, top speed %.1f, nose to the wind %.2f while hanging" % [a.nm, trips, A._t - from, top, into / maxf(n, 1)], trips >= 3 and n > 0 and into / maxf(n, 1) > 0.75)
		var near: Array = a.birds.filter(func(b): return b.k >= 1.0); var y0 := 0.0; var y1 := 0.0
		for b in near: y0 += (b.pos.y - b.spots[b.to].y) / near.size()
		for i in 420: A.A._fight = true; await _frames(1)
		for b in near: y1 += (b.pos.y - b.spots[b.to].y) / near.size()
		A.A._fight = false
		_check("%s: they climb away in a fight (%.1f m)" % [a.nm, y1 - y0], y1 - y0 > 4.0)
	_hold("junkyard"); await _frames(120)
	_check("far off they are not drawn or flown", A.birds.all(func(b): return b.k == 0.0 and b.every == 20))
	_check("trips %d, no way found %d, climbed over something %d" % [A.stats.trips, A.stats.stuck, A.stats.over], A.stats.stuck < A.stats.trips)
	_check("no collider, light or label", A.find_children("*", "CollisionObject3D", true, false).is_empty() and A.find_children("*", "Light3D", true, false).is_empty() and A.find_children("*", "Label3D", true, false).is_empty())
	print("[air499-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)

func _cost() -> void:
	A.timed = true
	for nm in ["gardens", "gallery", "yard_row", "plaza"]:
		_hold(nm); await _frames(200)
		var v: Array = []
		for i in 900: A.us = 0; await _frames(1); v.append(A.us)
		v.sort()
		print("[air499-cost] %s: mean %.0f us, median %d, p99 %d" % [nm, v.reduce(func(a, b): return a + b, 0) / 900.0, v[450], v[891]])

func _save(tag: String) -> void:
	get_viewport().disable_3d = false
	get_tree().paused = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
	img.save_jpg("%s_%s.jpg" % [_prefix, tag], 0.9)
	get_tree().paused = false
	get_viewport().disable_3d = true

func _shots() -> void:
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false): (cl as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 60.0; L.add_child(cam)
	for a in A.areas:
		var p := _hold(SPOTS[a.nm]); cam.global_position = p + Vector3(0, 1.8, 0); cam.make_current(); await _frames(200)
		if a.birds.is_empty(): continue
		var g = a.birds[0]
		for b in a.birds: if b.pos.distance_to(cam.global_position) < g.pos.distance_to(cam.global_position): g = b
		cam.look_at(g.pos); await _frames(12); cam.look_at(g.pos); await _save(a.nm + "_wide")
		cam.global_position = g.pos + Vector3(1.9, 0.9, 1.4); cam.look_at(g.pos); await _save(a.nm + "_close")
	# a flock over the islands
	for n in L.get_node("SkyWorld").get_children():
		if n.get_child_count() == 1 and n.get_child(0) is MultiMeshInstance3D and (n.get_child(0) as MultiMeshInstance3D).multimesh.use_custom_data and (n.get_child(0) as MultiMeshInstance3D).multimesh.instance_count in [8, 9, 10, 12]:
			var c: Vector3 = (n as Node3D).global_position
			cam.global_position = c + Vector3(14, 3, 14); cam.look_at(c); await _save("flock"); break
	print("[air499-shots] done ", A.areas.map(func(a): return [a.nm, a.spots.size(), a.birds.size()]))
