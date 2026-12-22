extends "res://scripts/level/arena406/arena406_log.gd"
## arena495 logger (dev), on top of arena406's:
##  `--arena495-census=<file>` (xvfb + `--rendering-method gl_compatibility --draw309-pc --no-batch`, with --no-title --no-bots
##     --no-cutscenes --no-capture; drawing is switched off, it only needs the MultiMeshes' real transforms): for every
##     fight floor, each drawn piece standing on it, as JSON lines: zone, name, owner, box, and `open`, the share of level
##     rays through its drawn shape (0.4 / 0.9 / 1.4 m up, both ways) that a shot would also fly through. Also every
##     collider with nothing drawn in it. census.py compares two of them.
##  `--arena495-hide=<file>` (as the census but with a fight: `--enemy-test=zone --story-from=<zone> --et-bot`): four times a
##     second, for every living bot and every dropped pickup on the gameplay camera's screen with a clear world ray to it,
##     whether a drawn piece with no collider stands in the way (rays to its middle and 0.4 m above it both stopped).
##  `--arena495-shots=<dir>` (same command line, any size, batching left on): a still of each spot in <dir>/spots.txt
##     (name lens_x,y,z look_x,y,z). Drawing is off between them.
var _tm := {}             # mesh rid id -> TriangleMesh

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_physics_process(false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arena495-census="):
			out = a.get_slice("=", 1)
			_census495.call_deferred()
		elif a.begins_with("--arena495-hide="):
			out = a.get_slice("=", 1)
			_hide495.call_deferred()
		elif a.begins_with("--arena495-shots="): _shots495.call_deferred(a.get_slice("=", 1))

func _pieces(L: Node) -> Array:
	var vis: Array = []         # { aabb, name, mesh, xf }
	for mi in L.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := mi as GeometryInstance3D
		if not g.is_visible_in_tree() or g is Label3D or g is GPUParticles3D or g is CPUParticles3D or _skip(g): continue
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			if (g as MeshInstance3D).skin != null: continue
			var me := (g as MeshInstance3D).mesh
			vis.append({ aabb = g.global_transform * me.get_aabb(), node = g, mesh = me, xf = g.global_transform, k = -1 })
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			var ma := mm.mesh.get_aabb()
			for k in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count):
				var xf := g.global_transform * mm.get_instance_transform(k)
				vis.append({ aabb = xf * ma, node = g, mesh = mm.mesh, xf = xf, k = k })
	return vis

func _owner_of(n: Node) -> String:
	var p: Node = n; var s: Array = []
	while p != null and p != Game.level:
		s.push_front(String(p.name))
		if p.get_script(): s.push_front("<" + String((p.get_script() as Script).resource_path).trim_prefix("res://scripts/") + ">"); break
		p = p.get_parent()
	return "/".join(s)

## [rays that meet the drawn shape, the ones of them nothing solid stops]
func _open(v: Dictionary, y0: float, ss: PhysicsDirectSpaceState3D) -> Array:
	var id := (v.mesh as Mesh).get_rid().get_id()
	if not _tm.has(id): _tm[id] = (v.mesh as Mesh).generate_triangle_mesh()
	var tm: TriangleMesh = _tm[id]
	if tm == null or absf((v.xf as Transform3D).basis.determinant()) < 1e-9: return [0, 0]
	var inv := (v.xf as Transform3D).affine_inverse()
	var a: AABB = v.aabb; var n := 0; var o := 0
	for ax in 2:
		var d := Vector3.RIGHT if ax == 0 else Vector3.BACK
		var side := Vector3.BACK if ax == 0 else Vector3.RIGHT
		var w: float = a.size.dot(side); var l: float = a.size.dot(d)
		for y in [0.4, 0.9, 1.4]:
			if y0 + y < a.position.y or y0 + y > a.end.y: continue
			for i in 5:
				var c := a.get_center(); c.y = y0 + y
				var from: Vector3 = c + side * w * ((i + 0.5) / 5.0 - 0.5) - d * (l * 0.5 + 0.05)
				if tm.intersect_segment(inv * from, inv * (from + d * (l + 0.1))).is_empty(): continue
				n += 1
				var q := PhysicsRayQueryParameters3D.create(from - d * 0.2, from + d * (l + 0.3)); q.collision_mask = 1; q.hit_from_inside = true
				if ss.intersect_ray(q).is_empty(): o += 1
	return [n, o]

func _census495() -> void:
	RenderingServer.render_loop_enabled = false
	for i in 1500: await get_tree().physics_frame
	var L: Node3D = Game.level
	var ss := get_viewport().world_3d.direct_space_state
	var vis := _pieces(L)
	var f := FileAccess.open(out, FileAccess.WRITE)
	for z in L.get("zones"):
		if not FIGHTS.has(String(z.id)): continue
		var R: Rect2 = (z.rect as Rect2).grow(1.0)
		var y0: float = float(z.get("y", 0.0))
		f.store_line(JSON.stringify({ zone = z.id, floor = [R.position.x, R.position.y, R.size.x, R.size.y, y0] }))
		for v in vis:
			var a: AABB = v.aabb
			var c := a.get_center()
			if not R.has_point(Vector2(c.x, c.z)) or a.position.y > y0 + 1.6 or a.end.y < y0 + 0.02 or a.position.y < y0 - 0.8: continue
			var mx := maxf(a.size.x, a.size.z)
			if mx > 8.0 or mx < 0.12: continue
			var op := _open(v, y0, ss) if a.size.y >= 0.4 else [0, 0]
			f.store_line(JSON.stringify({ zone = z.id, n = _path(v.node), k = v.k, o = _owner_of(v.node), c = [snappedf(c.x, 0.01), snappedf(c.y, 0.01), snappedf(c.z, 0.01)],
				s = [snappedf(a.size.x, 0.01), snappedf(a.size.y, 0.01), snappedf(a.size.z, 0.01)], y = snappedf(a.position.y - y0, 0.01), rays = op[0], open = op[1], m = (v.mesh as Mesh).resource_path.get_file() }))
	f.close()
	print("[a495] census done, %d pieces" % vis.size())
	get_tree().quit()

func _shots495(dir: String) -> void:
	RenderingServer.render_loop_enabled = false
	for i in 1500: await get_tree().physics_frame
	var cam := Camera3D.new(); cam.fov = 70.0; cam.near = 0.05; cam.far = 600.0
	get_tree().root.add_child(cam)
	get_tree().paused = true
	for l in get_tree().root.find_children("*", "Light3D", true, false): (l as Light3D).shadow_enabled = false      # (software GL is slow)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	for ln in FileAccess.get_file_as_string(dir + "/spots.txt").split("\n", false):
		var w := ln.split(" ", false)
		var p := w[1].split_floats(","); var q := w[2].split_floats(",")
		cam.global_position = Vector3(p[0], p[1], p[2]); cam.look_at(Vector3(q[0], q[1], q[2])); cam.reset_physics_interpolation(); cam.make_current()
		RenderingServer.render_loop_enabled = true
		for k in 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, w[0]])
		RenderingServer.render_loop_enabled = false
		print("[a495] still ", w[0], " ", Time.get_ticks_msec() / 1000)
		await get_tree().process_frame
	get_tree().quit()

# ---------------------------------------------------------------- what the dressing hides in a fight
var _gh: Array = []
var _hn := { "bot": [0, 0, 0], "pickup": [0, 0, 0] }      # looks, behind something solid, behind dressing
var _hby := {}
func _hide495() -> void:
	RenderingServer.render_loop_enabled = false
	for i in 900: await get_tree().physics_frame
	for v in _pieces(Game.level):
		var a: AABB = v.aabb
		if a.size.y < 0.4 or maxf(a.size.x, a.size.z) < 0.4 or maxf(a.size.x, a.size.z) > 12.0: continue
		var c := a.get_center()
		for z in Game.level.zones:
			if FIGHTS.has(String(z.id)) and (z.rect as Rect2).grow(6.0).has_point(Vector2(c.x, c.z)) and absf(a.position.y - float(z.get("y", 0.0))) < 2.5: _gh.append(v); break
	get_tree().root.tree_exiting.connect(_hide_done)
	while true:
		for i in 30: await get_tree().physics_frame
		var cam := get_viewport().get_camera_3d()
		if cam == null or Game.player == null: continue
		for b in get_tree().get_nodes_in_group("bots"):
			if is_instance_valid(b) and b is Node3D and not b.get("dead"): _look("bot", cam, b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0), b)
		var cb = Game.main.get("combat") if Game.main else null
		if cb != null and cb.get("pickups") is Array:
			for p in cb.pickups: if is_instance_valid(p.node): _look("pickup", cam, (p.node as Node3D).global_position, null)

func _look(kind: String, cam: Camera3D, c: Vector3, b) -> void:
	var from := cam.global_position
	if not cam.is_position_in_frustum(c) or from.distance_to(c) > 45.0: return
	_hn[kind][0] += 1
	var q := PhysicsRayQueryParameters3D.create(from, c); q.collision_mask = 1
	var ex: Array[RID] = [Game.player.get_rid()]
	if b is CollisionObject3D: ex.append((b as CollisionObject3D).get_rid())
	q.exclude = ex
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
	if h and (h.position as Vector3).distance_to(c) > 0.6: _hn[kind][1] += 1; return
	var up := c + Vector3(0, 0.4, 0)
	for v in _gh:
		var a: AABB = v.aabb
		if not is_instance_valid(v.node) or not (v.node as GeometryInstance3D).is_visible_in_tree(): continue
		if not a.intersects_segment(from, c) or a.has_point(from): continue
		var id := (v.mesh as Mesh).get_rid().get_id()
		if not _tm.has(id): _tm[id] = (v.mesh as Mesh).generate_triangle_mesh()
		if _tm[id] == null or absf((v.xf as Transform3D).basis.determinant()) < 1e-9: continue
		var inv := (v.xf as Transform3D).affine_inverse()
		var to := c + (from - c).normalized() * 0.5
		var hit := true
		for t in [to, to + (up - c)]:
			if (_tm[id] as TriangleMesh).intersect_segment(inv * from, inv * t).is_empty(): hit = false; break
		if not hit: continue
		_hn[kind][2] += 1
		var k := "%s behind %s#%d at %s" % [kind, _owner_of(v.node), v.k, a.get_center().snapped(Vector3.ONE * 0.1)]
		_hby[k] = int(_hby.get(k, 0)) + 1
		return

func _hide_done() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line("looks %s pieces %d" % [JSON.stringify(_hn), _gh.size()])
	var ks := _hby.keys(); ks.sort_custom(func(x, y): return _hby[x] > _hby[y])
	for k in ks.slice(0, 25): f.store_line("%d %s" % [_hby[k], k])
	f.close()
