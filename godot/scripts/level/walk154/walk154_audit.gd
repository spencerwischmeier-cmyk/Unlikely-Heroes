extends Node
## walk154 dev audit (`--walk154-audit=<out file>`, with --no-title --no-cutscenes --no-capture --no-bots --save=<name>): lists every visible
## mesh with a flat, wide top and no collider under that top. Dev only.
var _out := ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--walk154-audit="): _out = a.substr(16)
		if a.begins_with("--walk154-views="): _views(a.substr(16)); return
		if a.begins_with("--walk154-probe="): _probe(a.substr(16)); return
		if a.begins_with("--walk154-info="): _info(a.substr(15)); return
	_go.call_deferred()
func _go() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 500:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var L = Game.level
	var sp := L.get_world_3d().direct_space_state
	var rows: Array = []
	var cache := {}
	var n := 0
	for node in L.find_children("*", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		if m.mesh == null or m.skin != null: continue
		var tn := String(L.get_path_to(m).get_name(0))
		if tn.begins_with("WorldBeyond") or tn.begins_with("SkyWorld"): continue
		var bx: AABB = m.global_transform * m.get_aabb()
		if bx.size.x < 0.8 or bx.size.z < 0.8 or bx.size.y > 40.0: continue
		for cl in _clusters(m):
			var top: float = cl.y
			var area: float = cl.a
			var ctr: Vector3 = cl.c
			var solid := 0
			var tot := 0
			for pt in cl.pts:
				tot += 1
				var q := PhysicsRayQueryParameters3D.create(pt + Vector3.UP * 1.0, pt + Vector3.DOWN * 0.4)
				q.collision_mask = 1
				if not sp.intersect_ray(q).is_empty(): solid += 1
			if solid * 2 >= tot: continue
			var q2 := PhysicsRayQueryParameters3D.create(ctr + Vector3.DOWN * 0.1, ctr + Vector3.DOWN * 60.0)
			q2.collision_mask = 1
			var h2 := sp.intersect_ray(q2)
			var elev := 99.0 if h2.is_empty() else top - (h2.position as Vector3).y
			if elev < 0.35 or elev > 6.5: continue
			var vis := m.is_visible_in_tree() and m.layers != 0
			var nm := String(L.get_path_to(m))
			var anc := ""
			var pp: Node = m
			for i in 4:
				pp = pp.get_parent()
				if pp == null or pp == L: break
				anc += " <" + pp.get_class() + ":" + String(pp.name).left(18) + (":ch%d" % pp.get_child_count())
			rows.append("%7.2f | %s%s | ctr %s ext %s top %.2f area %.1f elev %.2f vis %s solid %d/%d ANC %s" % [area * (1.0 / (1.0 + absf(elev - 1.5))), nm, "", ctr.snapped(Vector3(.1,.1,.1)), cl.ext.snapped(Vector3(.1,.1,.1)), top, area, elev, vis, solid, tot, anc])
	rows.sort()
	rows.reverse()
	var f := FileAccess.open(_out, FileAccess.WRITE)
	for r in rows: f.store_line(r)
	f.close()
	print("[walk154-audit] ", rows.size(), " rows -> ", _out)
	get_tree().quit()

## upward-facing triangles grouped by height (0.1 m): [{y, a, c, ext, pts}] for groups of 0.64 m2+ and 0.8 m x 0.8 m+
func _clusters(m: MeshInstance3D) -> Array:
	var out: Array = []
	var f: PackedVector3Array = m.mesh.get_faces()
	if f.size() > 60000 or f.size() < 3: return out
	var xf := m.global_transform
	var g := {}
	for i in range(0, f.size(), 3):
		var a := xf * f[i]; var b := xf * f[i + 1]; var c := xf * f[i + 2]
		var nr := (b - a).cross(c - a)
		var ar := nr.length() * 0.5
		if ar < 0.0001 or nr.normalized().y < 0.95: continue
		var ctr := (a + b + c) / 3.0
		var key := int(round(ctr.y * 10.0))
		if not g.has(key): g[key] = {y = ctr.y, a = 0.0, c = Vector3.ZERO, lo = Vector3.INF, hi = -Vector3.INF, pts = []}
		var e: Dictionary = g[key]
		e.a += ar; e.c += ctr * ar
		e.lo = e.lo.min(a.min(b).min(c)); e.hi = e.hi.max(a.max(b).max(c))
		if e.pts.size() < 40 and (i / 3) % 3 == 0: e.pts.append(ctr)
	for k in g:
		var e: Dictionary = g[k]
		if e.a < 0.64: continue
		var ext: Vector3 = e.hi - e.lo
		if ext.x < 0.8 or ext.z < 0.8: continue
		if e.pts.is_empty(): continue
		out.append({y = e.y, a = e.a, c = e.c / e.a, ext = ext, pts = e.pts})
	return out

## dev: `--walk154-views=<prefix>:x,y,z,tx,ty,tz;...` saves one picture per view (frame-grabbed from a free camera)
func _views(spec: String) -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var pre := spec.get_slice(":", 0)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 65.0; cam.current = true
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var n := 0
	for v in spec.get_slice(":", 1).split(";", false):
		var f := v.split_floats(",")
		Game.player.global_position = Vector3(f[0], f[1] + 3.0, f[2] + 8.0)
		cam.global_position = Vector3(f[0], f[1], f[2])
		cam.look_at(Vector3(f[3], f[4], f[5]), Vector3.UP)
		for i in 8:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [pre, n]); n += 1
	get_tree().quit()

## dev: `--walk154-probe=x,y,z;...` lists what is within 2.5 m (sideways) of each point and what a ray down from 1.5 m above it hits
func _probe(spec: String) -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 400:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var L = Game.level
	var sp := L.get_world_3d().direct_space_state
	for v in spec.split(";", false):
		var f := v.split_floats(",")
		var p := Vector3(f[0], f[1], f[2])
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 30.0); q.collision_mask = 1
		var h := sp.intersect_ray(q)
		print("[probe] ", p, " ray down hits ", (h.collider.get_path() if not h.is_empty() else "nothing"), " at ", (h.position if not h.is_empty() else Vector3.ZERO))
		for node in L.find_children("*", "MeshInstance3D", true, false):
			var m := node as MeshInstance3D
			if m.mesh == null or m.skin != null: continue
			var bx: AABB = m.global_transform * m.get_aabb()
			if not bx.grow(1.2).has_point(p) and not (bx.grow(2.0).intersects(AABB(p - Vector3(1, 2, 1), Vector3(2, 6, 2)))): continue
			if bx.size.length() > 60.0: continue
			var col := 0
			var pp: Node = m
			for i in 3:
				for c in pp.get_children(): if c is CollisionObject3D: col += 1
				pp = pp.get_parent()
			print("   ", L.get_path_to(m), " box ", bx.position.snapped(Vector3(.1,.1,.1)), bx.size.snapped(Vector3(.1,.1,.1)), " colliders nearby ", col, " vis ", m.is_visible_in_tree())
	get_tree().quit()

## dev: `--walk154-info=<path part>;...` prints class, mesh and material of the meshes whose level path ends with a part
func _info(spec: String) -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 400:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var L = Game.level
	for node in L.find_children("*", "MeshInstance3D", true, false):
		var pth := String(L.get_path_to(node))
		for part in spec.split(";", false):
			if pth.ends_with(part):
				var m := node as MeshInstance3D
				var sz := ""
				if m.mesh is BoxMesh: sz = str((m.mesh as BoxMesh).size)
				elif m.mesh is CylinderMesh: sz = "r %s h %s" % [(m.mesh as CylinderMesh).top_radius, (m.mesh as CylinderMesh).height]
				var mat: Material = m.material_override
				if mat == null and m.mesh.get_surface_count() > 0: mat = m.mesh.surface_get_material(0)
				print("[info] ", pth, " ", m.mesh.get_class(), " ", sz, " mat ", (mat.get_class() if mat != null else "-"), " ", (str((mat as StandardMaterial3D).albedo_color) if mat is StandardMaterial3D else ""), " scale ", m.scale, " parent ", m.get_parent().name)
	get_tree().quit()
