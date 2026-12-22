extends Node
## yard501 stills (test only; xvfb, gl_compatibility + `--draw309-pc --set260-force-pc`, `--fixed-fps 30`):
##   --yard501-shots=<out dir> --yard501-views=<file>   lines `name ex ey ez tx ty tz [fov]` (eye, target, world metres)
##   --yard501-wait=s (default 26 game seconds, 3D off: past the late look passes)
##   --yard501-pick=<file>   instead of stills: lines `name ex ey ez tx ty tz fov u v` (u, v 0..1 across a 16:9 picture);
##                           prints the two nearest drawn meshes under that point (path, mesh, material, colour)
##   --yard501-list=x,y,z,r   prints every drawn piece whose centre is within r m (shown or not, layers, mesh, material)
## HUD, Vesk and Dodger hidden. Prints how long each part took. Quits when done.
##   --yard501-fast   for looking around: no shadows, MSAA or probes, nothing past 70 m (about ten times quicker)
const FRAMES := 2   ## drawn per view: the first sets up new materials, the last is saved
var gtime := 0.0

func _physics_process(dt: float) -> void: gtime += dt

func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dir := _arg("--yard501-shots")
	var wait := float(_arg("--yard501-wait", "26"))
	DirAccess.make_dir_recursive_absolute(dir)
	var vp := get_viewport()
	vp.disable_3d = true
	while gtime < wait: await get_tree().physics_frame
	print("[yard501] waited, %.1f s real" % (Time.get_ticks_msec() / 1000.0))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--yard501-list="): _list(a.substr(15))
	if _arg("--yard501-list") != "" and _arg("--yard501-pick") == "": get_tree().quit(); return
	if _arg("--yard501-pick") != "": _pick(); get_tree().quit(); return
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 65.0; cam.far = 1500.0
	add_child(cam)
	for p in [Game.player, get_tree().get_first_node_in_group("dodger")]:
		if p is Node3D: p.set_physics_process(false); p.visible = false
	if OS.get_cmdline_user_args().has("--yard501-fast"):
		cam.far = 70.0; vp.msaa_3d = Viewport.MSAA_DISABLED
		for l in get_tree().root.find_children("*", "Light3D", true, false): (l as Light3D).shadow_enabled = false
		for l in get_tree().root.find_children("*", "ReflectionProbe", true, false): (l as Node3D).visible = false
	for v in get_tree().root.find_children("*", "SubViewport", true, false): (v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	var f := FileAccess.open(_arg("--yard501-views"), FileAccess.READ)
	while f and not f.eof_reached():
		var p := f.get_line().strip_edges().split(" ", false)
		if p.size() < 7: continue
		cam.fov = float(p[7]) if p.size() > 7 else 65.0
		cam.current = true
		cam.global_position = Vector3(float(p[1]), float(p[2]), float(p[3]))
		cam.look_at(Vector3(float(p[4]), float(p[5]), float(p[6])))
		cam.reset_physics_interpolation()
		if Game.player: Game.player.global_position = cam.global_position - Vector3(0, 1.5, 0)
		for i in int(_arg("--yard501-settle", "4")): await get_tree().process_frame   # distance fades and streaming settle, not drawn
		vp.disable_3d = false
		for i in FRAMES: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s.png" % [dir, p[0]])
		vp.disable_3d = true
		print("[yard501] saved %s, %.1f s real" % [p[0], Time.get_ticks_msec() / 1000.0])
	get_tree().quit()

func _pick() -> void:
	var geo: Array = []   # [node, mesh, world transform, instance]
	for n in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not (n as Node3D).is_visible_in_tree(): continue
		if n is MeshInstance3D and n.mesh: geo.append([n, n.mesh, n.global_transform, -1])
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			var c: int = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
			for i in c: geo.append([n, n.multimesh.mesh, n.global_transform * n.multimesh.get_instance_transform(i), i])
	var f := FileAccess.open(_arg("--yard501-pick"), FileAccess.READ)
	while f and not f.eof_reached():
		var p := f.get_line().strip_edges().split(" ", false)
		if p.size() < 10: continue
		var eye := Vector3(float(p[1]), float(p[2]), float(p[3]))
		var b := Basis.looking_at(Vector3(float(p[4]), float(p[5]), float(p[6])) - eye)
		var h := tan(deg_to_rad(float(p[7])) * 0.5)
		var dir := (b * Vector3((float(p[8]) * 2 - 1) * h * 16.0 / 9.0, (1 - float(p[9]) * 2) * h, -1)).normalized()
		var hits: Array = []
		for g in geo:
			var x: Transform3D = g[2]
			if absf(x.basis.determinant()) < 1e-9: continue
			var inv := x.affine_inverse()
			var o := inv * eye; var d := inv.basis * dir
			var box: AABB = (g[1] as Mesh).get_aabb().grow(0.001)
			if not box.has_point(o) and box.intersects_ray(o, d) == null: continue
			for s in g[1].get_surface_count():
				var arr: Array = g[1].surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ix = arr[Mesh.ARRAY_INDEX]
				var cnt: int = ix.size() if ix else v.size()
				for t in range(0, cnt - 2, 3):
					var a := v[ix[t]] if ix else v[t]; var b2 := v[ix[t + 1]] if ix else v[t + 1]; var c2 := v[ix[t + 2]] if ix else v[t + 2]
					var r = Geometry3D.ray_intersects_triangle(o, d, a, b2, c2)
					if r != null: hits.append([eye.distance_to(x * (r as Vector3)), g, s])
		hits.sort_custom(func(a, b3): return a[0] < b3[0])
		print("[pick] == ", p[0], " (", p[8], ", ", p[9], ")")
		var seen := {}
		for q in hits:
			var n: GeometryInstance3D = q[1][0]
			if seen.has([n, q[1][3]]): continue
			seen[[n, q[1][3]]] = true
			var m: Material = n.material_override
			if m == null: m = (n as MeshInstance3D).get_active_material(q[2]) if n is MeshInstance3D else (q[1][1] as Mesh).surface_get_material(q[2])
			var md := str(m)
			if m is StandardMaterial3D: md = "std col %s r %.2f m %.2f tex %s nrm %s %s %s" % [m.albedo_color.to_html(), m.roughness, m.metallic, m.albedo_texture, m.normal_texture, "UNSHADED" if m.shading_mode == 0 else "", "EMIT %s" % m.emission if m.emission_enabled else ""]
			elif m is ShaderMaterial: md = "shader %s" % (m.shader.resource_path if m.shader.resource_path != "" else m.shader.code.left(60).c_escape())
			var x2: Transform3D = q[1][2]
			print("[pick]  %.1f m %s #%d mesh %s %s aabb %s at %s | %s" % [q[0], Game.level.get_path_to(n), q[1][3], q[1][1].get_class(), q[1][1].resource_path, (x2.basis.get_scale() * q[1][1].get_aabb().size).snapped(Vector3.ONE * 0.01), x2.origin.snapped(Vector3.ONE * 0.01), md])
			if seen.size() >= int(_arg("--yard501-hits", "2")): break

func _list(q: String) -> void:
	if not q.contains(","):   # by name
		for n in Game.level.find_children("*" + q + "*", "", true, false): print("[list] ", Game.level.get_path_to(n), " ", n.global_position if n is Node3D else "", " vis ", n.is_visible_in_tree() if n is Node3D else "")
		for n in Game.level.find_children("*", "MeshInstance3D", true, false):
			if n.has_meta(q): print("[list] meta ", Game.level.get_path_to(n), " ", n.global_position, " size ", n.mesh.get_aabb().size, " ", n.get_meta(q), " siblings within 5 cm: ", n.get_parent().get_children().filter(func(o): return o != n and o is MeshInstance3D and o.position.distance_to(n.position) < 0.05).map(func(o): return "%s %s vis %s" % [o.name, o.mesh.get_aabb().size, o.visible]))
		return
	var v := q.split(",")
	var at := Vector3(float(v[0]), float(v[1]), float(v[2]))
	print("[list] == ", q)
	for n in Game.level.find_children("*", "MeshInstance3D", true, false):
		if n.mesh == null: continue
		var c: Vector3 = n.global_transform * (n.mesh as Mesh).get_aabb().get_center()
		if c.distance_to(at) > float(v[3]): continue
		var m: Material = n.material_override if n.material_override else n.get_active_material(0)
		print("[list]  %s vis %s layers %d mesh %s %s c %s | %s" % [Game.level.get_path_to(n), n.is_visible_in_tree(), n.layers, n.mesh.get_class(),
			((n.global_basis.get_scale() * n.mesh.get_aabb().size) as Vector3).snapped(Vector3.ONE * 0.01), c.snapped(Vector3.ONE * 0.01),
			(m.albedo_color.to_html() if m is BaseMaterial3D else (m.shader.resource_path if m is ShaderMaterial else "-"))])
