extends Node
## place310 probe (`--place310-probe=<out prefix>` with --no-title --no-bots --no-cutscenes --no-capture, under a real renderer:
## xvfb + gl_compatibility, since multimesh instances read as identity headless). Every placed pickup in level 1 (washers and
## pages from Collectibles, Secrets caches, loose sprockets of DocksAnim / MastFX / TerraceLife / GardenLife) is checked against
## the drawn scenery (every visible mesh and multimesh instance, as two-sided trimesh in a private physics space) and against
## moving pieces near it:
##   inside     of 6 rays out from the pickup, how many first meet a back face (5-6: it sits inside a solid)
##   overlap    how far its swept ball (visual radius + 0.12 m bob) reaches into drawn geometry, and into what
##   views      of 16 eye-height views 5 m out all round (and 8 more from 3 m above), how many see it (rays to its centre)
##   stand      of those views, how many stand on a floor (a place a player could be) and still see it
##   floor      metres down to the first surface under it
##   col        the ball overlaps game collision (a player would have to clip into a body to touch it)
##   mover      a nearby moving mesh (anything whose transform changes over 20 s with Vesk close by) that reaches the ball, how far
## Writes <prefix>.tsv and quits. `--place310-only=<id substring>`.
var out := ""
var only := ""
var space: RID
var rows: Array = []
var _shape_cache := {}
var obs: Array = []          # [node, mesh, xform, aabb, inst]
var grid := {}
const CELL := 6.0
const R_VIEW := 5.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--place310-probe="): out = a.get_slice("=", 1)
		if a.begins_with("--place310-only="): only = a.get_slice("=", 1)
	_run.call_deferred()

func _wait(n: int) -> bool:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return false
	return true

func _pickups(L: Node) -> Array:
	var ps: Array = []
	var col: Node = Game.main.get_node_or_null("Collectibles")
	if col and "items" in col:
		for it in col.items:
			if is_instance_valid(it.node): ps.append({ kind = it.kind, id = it.id, node = it.node })
	var sec: Node = L.find_child("Secrets", true, false)
	if sec and "caches" in sec:
		for c in sec.caches:
			if is_instance_valid(c.node): ps.append({ kind = "cache", id = c.id, node = c.node })
	for hn in ["DocksAnim", "MastFX", "TerraceLife", "GardenLife"]:
		var h: Node = L.find_child(hn, true, false)
		if h == null or not ("sprockets" in h): continue
		var k := 0
		for s in h.sprockets:
			var n = s.get("node", s.get("n"))
			if n is Node3D and is_instance_valid(n): ps.append({ kind = "sprocket", id = "%s_%s" % [hn, s.get("id", str(k))], node = n })
			k += 1
	return ps

func _run() -> void:
	if not await _wait(240): return
	Engine.max_fps = 0
	var L: Node = Game.level
	var b = Game.main.get_node_or_null("ZzzBatcher")
	var t := 0
	while b != null and "done" in b and not b.done and t < 4000:
		if not await _wait(10): return
		t += 10
	if not await _wait(60): return
	space = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(space, true)
	var ps := _pickups(L)
	print("[place310] %d pickups" % ps.size())
	var own := {}
	for p in ps:
		for m in (p.node as Node).find_children("*", "GeometryInstance3D", true, false): own[m] = true
		own[p.node] = true
	# drawn scenery
	for g in L.find_children("*", "GeometryInstance3D", true, false):
		if own.has(g) or not (g as Node3D).is_visible_in_tree() or _skip(g): continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			var mi := g as MeshInstance3D
			_add_obs(mi, mi.mesh, mi.global_transform, -1)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for i in cnt: _add_obs(g, mm.mesh, (g as Node3D).global_transform * mm.get_instance_transform(i), i)
	print("[place310] %d obstacles" % obs.size())
	get_viewport().disable_3d = true   # the multimesh reads are done: stop drawing, so the frames below are cheap
	var meshes: Array = []   # every visible MeshInstance3D, once (movers are found among these near each pickup)
	for g in L.find_children("*", "MeshInstance3D", true, false):
		if not own.has(g) and not _skip(g) and (g as MeshInstance3D).mesh and (g as Node3D).is_visible_in_tree(): meshes.append(g)
	var mgrid := {}
	for g in meshes: (mgrid.get_or_add(Vector3i(((g as Node3D).global_position / 8.0).floor()), []) as Array).append(g)
	var pl: Node3D = Game.player
	if pl: pl.set_physics_process(false); pl.set_process(false)
	var wspace := (L as Node3D).get_world_3d().direct_space_state
	var n := 0
	for p in ps:
		n += 1
		if only != "" and not String(p.id).contains(only): continue
		if not is_instance_valid(p.node): continue
		var nd: Node3D = p.node
		var c := _centre(nd)
		var r := _radius(nd, c) + 0.12
		if pl: pl.global_position = c + Vector3(3.0, 1.0, 0.0)   # near enough to wake the life passes, too far to collect
		# movers near it: meshes whose pose changes while Vesk stands by
		var near: Array = []
		for i in _near(c, 4.0): near.append(i)
		var cand_m := {}
		var cc := Vector3i((c / 8.0).floor())
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					for g in mgrid.get(cc + Vector3i(dx, dy, dz), []):
						if is_instance_valid(g) and (g as Node3D).global_position.distance_to(c) < 6.0: cand_m[g] = (g as Node3D).global_transform
		var body := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_space(body, space)
		var idmap: Array = []
		for i in _near(c, R_VIEW + 3.0):
			var sh := _shape(obs[i][1])
			if sh == null: continue
			PhysicsServer3D.body_add_shape(body, sh.get_rid(), obs[i][2]); idmap.append(i)
		if not await _wait(2): return
		var st := PhysicsServer3D.space_get_direct_state(space)
		var res := _static_checks(st, c, r, idmap)
		res.col = _col_clip(wspace, c, minf(r, 0.35))
		PhysicsServer3D.free_rid(body)
		# mover pass: 20 s of poses, every 0.5 s
		var mv := { d = 0.0, what = "" }
		var poses := {}
		Engine.time_scale = 4.0   # 20 s of game time in 40 samples, 4 frames each
		for s in 40:
			if not await _wait(4): return
			for g in cand_m:
				if not is_instance_valid(g): continue
				var x: Transform3D = (g as Node3D).global_transform
				if not x.is_equal_approx(cand_m[g]) or poses.has(g): (poses.get_or_add(g, []) as Array).append(x)
		Engine.time_scale = 1.0
		for g in poses:
			if not is_instance_valid(g): continue
			var sh := _shape((g as MeshInstance3D).mesh)
			if sh == null: continue
			var mb := PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(mb, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_space(mb, space)
			PhysicsServer3D.body_add_shape(mb, sh.get_rid())
			for x in poses[g]:
				PhysicsServer3D.body_set_state(mb, PhysicsServer3D.BODY_STATE_TRANSFORM, x)
				if not await _wait(1): return
				var d := _reach_into(PhysicsServer3D.space_get_direct_state(space), c, r)
				if d > mv.d: mv = { d = d, what = _desc(g) }
			PhysicsServer3D.free_rid(mb)
		var ar: String = Snd.director._locate(c) if Snd.director else "?"
		rows.append([p.kind, p.id, ar, "%.1f,%.1f,%.1f" % [c.x, c.y, c.z], "%.2f" % r, res.inside, "%.2f" % res.ov, res.into,
			res.views, res.stand, "%.2f" % res.floor, res.col, "%.2f" % mv.d, mv.what])
		print("[place310] %d/%d %s %s inside %d ov %.2f views %d stand %d floor %.2f col %s mover %.2f" % [n, ps.size(), p.kind, p.id, res.inside, res.ov, res.views, res.stand, res.floor, res.col, mv.d])
	_write()
	get_tree().quit()

func _static_checks(st: PhysicsDirectSpaceState3D, c: Vector3, r: float, idmap: Array) -> Dictionary:
	var res := { inside = 0, ov = 0.0, into = "", views = 0, stand = 0, floor = -1.0 }
	var q := PhysicsRayQueryParameters3D.new()
	for d in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		q.from = c; q.to = c + d * 30.0; q.hit_back_faces = true
		var h := st.intersect_ray(q)
		if not h.is_empty() and (h.normal as Vector3).dot(d) > 0.0: res.inside += 1
		if d == Vector3.DOWN and not h.is_empty(): res.floor = c.y - (h.position as Vector3).y
	# overlap depth: the ball shrinks until it is clear
	var full := _hit(st, c, r)
	if not full.is_empty():
		var lo := 0.0; var hi := r
		for k in 7:
			var mid := (lo + hi) * 0.5
			if _hit(st, c, mid).is_empty(): lo = mid
			else: hi = mid
		res.ov = r - lo
		var sid: int = full[0].shape
		if sid >= 0 and sid < idmap.size(): res.into = _desc(obs[idmap[sid]][0]) + ("#%d" % obs[idmap[sid]][4] if obs[idmap[sid]][4] >= 0 else "")
	# sight: 16 around at eye height, 8 from above
	for k in 24:
		var a := TAU * k / (16.0 if k < 16 else 8.0)
		var eye := c + Vector3(cos(a) * R_VIEW, 1.2 if k < 16 else 3.0, sin(a) * R_VIEW)
		q.from = eye; q.to = c + (eye - c).normalized() * r; q.hit_back_faces = true
		if st.intersect_ray(q).is_empty():
			res.views += 1
			q.from = eye; q.to = eye + Vector3(0, -3.5, 0)
			var f := st.intersect_ray(q)
			if not f.is_empty() and (f.normal as Vector3).y > 0.6: res.stand += 1
	return res

func _hit(st: PhysicsDirectSpaceState3D, c: Vector3, r: float) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new(); sp.radius = maxf(r, 0.01)
	q.shape = sp; q.transform = Transform3D(Basis.IDENTITY, c)
	return st.intersect_shape(q, 4)

func _reach_into(st: PhysicsDirectSpaceState3D, c: Vector3, r: float) -> float:
	if _hit(st, c, r).is_empty(): return 0.0
	var lo := 0.0; var hi := r
	for k in 6:
		var mid := (lo + hi) * 0.5
		if _hit(st, c, mid).is_empty(): lo = mid
		else: hi = mid
	return r - lo

func _col_clip(st: PhysicsDirectSpaceState3D, c: Vector3, r: float) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new(); sp.radius = r
	q.shape = sp; q.transform = Transform3D(Basis.IDENTITY, c); q.collide_with_areas = false
	for h in st.intersect_shape(q, 4):
		if h.collider is StaticBody3D: return _path(h.collider)
	return ""

func _centre(nd: Node3D) -> Vector3:
	var ab := _gaabb(nd)
	return ab.get_center() if ab.size != Vector3.ZERO else nd.global_position

func _radius(nd: Node3D, c: Vector3) -> float:
	var ab := _gaabb(nd)
	return maxf(0.15, ab.size.length() * 0.5) if ab.size != Vector3.ZERO else 0.3

func _gaabb(nd: Node3D) -> AABB:
	var ab := AABB(); var first := true
	for m in nd.find_children("*", "GeometryInstance3D", true, false):
		if not (m is MeshInstance3D) or not (m as GeometryInstance3D).is_visible_in_tree(): continue
		var b := (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		if b.size.length() > 4.0: continue   # glow sprites / beams
		ab = b if first else ab.merge(b); first = false
	return ab

func _add_obs(n: Node, m: Mesh, x: Transform3D, inst: int) -> void:
	var ab := x * m.get_aabb()
	if ab.size.length() > 250.0 or ab.size.length() < 0.05: return
	var i := obs.size()
	obs.append([n, m, x, ab, inst])
	var a := (ab.position / CELL).floor(); var b := (ab.end / CELL).floor()
	if (b - a).length() > 40: return
	for gx in range(int(a.x), int(b.x) + 1):
		for gy in range(int(a.y), int(b.y) + 1):
			for gz in range(int(a.z), int(b.z) + 1): (grid.get_or_add(Vector3i(gx, gy, gz), []) as Array).append(i)

func _near(c: Vector3, d: float) -> Array:
	var ab := AABB(c - Vector3.ONE * d, Vector3.ONE * d * 2)
	var seen := {}
	var a := (ab.position / CELL).floor(); var b := (ab.end / CELL).floor()
	for gx in range(int(a.x), int(b.x) + 1):
		for gy in range(int(a.y), int(b.y) + 1):
			for gz in range(int(a.z), int(b.z) + 1):
				for i in grid.get(Vector3i(gx, gy, gz), []):
					if not seen.has(i) and (obs[i][3] as AABB).intersects(ab): seen[i] = true
	return seen.keys()

func _shape(m: Mesh) -> ConcavePolygonShape3D:
	if _shape_cache.has(m): return _shape_cache[m]
	var s: ConcavePolygonShape3D = null
	if m.get_faces().size() >= 3:
		s = ConcavePolygonShape3D.new(); s.set_faces(m.get_faces()); s.backface_collision = true
	_shape_cache[m] = s
	return s

func _skip(n: Node) -> bool:
	if n is GPUParticles3D or n is CPUParticles3D or n is Label3D or n is Decal: return true
	var p := n
	for i in 14:
		if p == null or p == Game.level: return false
		if p is CharacterBody3D or p is RigidBody3D or p is Skeleton3D: return true
		var nm := String(p.name)
		if nm.begins_with("Crowd") or nm.contains("Citizen") or nm.contains("SkyWorld") or nm.contains("Wayfind") or nm.contains("Ping"): return true
		p = p.get_parent()
	return false

func _desc(n) -> String:
	if not is_instance_valid(n): return "(freed)"
	var m: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else ((n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D else null)
	var mt := (m.resource_path.get_file() + "::" if m and m.resource_path != "" else "") + (m.get_class() if m else "?")
	return "%s [%s %s]" % [_path(n), mt, str((m.get_aabb().size * 10).round() / 10) if m else ""]

func _path(n) -> String:
	if not is_instance_valid(n): return "(freed)"
	var p: Node = n; var s := ""
	for i in 4:
		if p == null or p == Game.level: break
		s = String(p.name) + ("/" + s if s != "" else ""); p = p.get_parent()
	return s

func _write() -> void:
	var f := FileAccess.open(out + ".tsv", FileAccess.WRITE)
	f.store_line("kind\tid\tarea\tpos\tradius\tinside6\toverlap_m\tinto\tviews24\tstand_views\tfloor_m\tcol_clip\tmover_m\tmover")
	for r in rows: f.store_line("\t".join(r.map(func(v): return str(v))))
	f.close()
	print("[place310] wrote %s.tsv (%d rows)" % [out, rows.size()])
