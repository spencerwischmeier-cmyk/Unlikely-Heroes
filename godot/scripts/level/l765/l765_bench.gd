extends SceneTree
## l765 (dev only): the poses --l765-look saved, drawn again on Forward+ in the piece of level --l765-cut saved, under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --resolution 960x540 -s res://scripts/level/l765/l765_bench.gd -- --quality=pc --cut=<file.scn> --poses=<poses.jsonl> --out=<dir> [--only=0,3]
## Four pictures a pose, named as --l765-look names them, so look.py scores both.
func _initialize() -> void: _run.call_deferred()
func _arg(k: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return ""
func _run() -> void:
	await process_frame
	var out := _arg("--out"); DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/level/wind225/wind225.gd").ensure()
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false; mn.env.ssr_enabled = false; mn.env.ssil_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	root.msaa_3d = Viewport.MSAA_DISABLED; root.use_taa = false
	var only := _arg("--only").split(",", false)
	var poses: Array = Array(FileAccess.get_file_as_string(_arg("--poses")).split("\n", false)).map(func(l): return JSON.parse_string(l)).filter(func(q): return only.is_empty() or only.has(str(int(q.i))))
	var cut: Node3D = load(_arg("--cut")).instantiate()
	_thin(cut, poses, (w.find_children("*", "DirectionalLight3D", true, false)[0] as Node3D).global_basis.z)
	w.add_child(cut)
	var cam := Camera3D.new(); cam.far = 1500.0; cam.near = 0.05; w.add_child(cam); cam.current = true
	var d: Node3D = load("res://scripts/cutscene/drone_actor.gd").new(); w.add_child(d)
	RenderingServer.render_loop_enabled = false
	for i in 5: await process_frame
	d.set_process(false)
	for p: Dictionary in poses:
		cam.fov = p.fov; cam.global_transform = str_to_var(p.cam); d.global_transform = str_to_var(p.d); d.model.transform = str_to_var(p.model)
		for k in 4: d.jets[k].scale = Vector3(1, p.jets[k], 1); d.jets[k].visible = p.vis
		var ln2: Vector2 = str_to_var(p.lean)
		for h: Node3D in d._jet_holders: h.rotation = Vector3(ln2.x, 0, ln2.y)
		cam.reset_physics_interpolation(); d.reset_physics_interpolation()
		var pre := "%s/%02d" % [out, int(p.i)]
		await _grab(pre + "_a.png")
		d.visible = false; await _grab(pre + "_none.png"); d.visible = true
		for h: Node3D in d._jet_holders: h.visible = false
		await _grab(pre + "_nojet.png")
		for h: Node3D in d._jet_holders: h.visible = true
		var ms: Array = d.model.get_node("DodgerBody").find_children("*", "MeshInstance3D", true, false)
		var keep: Array = ms.map(func(m): return m.get_surface_override_material(0))
		for m in ms: m.set_surface_override_material(0, null)
		await _grab(pre + "_old.png")
		for i in ms.size(): ms[i].set_surface_override_material(0, keep[i])
		print("[bench] ", int(p.i))
	quit()
## only what stands behind or round him in these pictures, and what may throw its shadow on him (the whole arena needs 9 GB and never got through its shaders)
func _thin(cut: Node3D, poses: Array, sun: Vector3) -> void:
	var rays: Array = []
	for p in poses:
		var c: Vector3 = (str_to_var(p.cam) as Transform3D).origin; var d: Vector3 = (str_to_var(p.d) as Transform3D).origin
		rays.append([c, (d - c).normalized(), 0.22, 120.0]); rays.append([d, sun, 0.02, 60.0])
	var n := 0
	for g: Node3D in cut.get_children():
		var b: AABB = g.transform * (g as VisualInstance3D).get_aabb() if g is GeometryInstance3D else AABB(g.position, Vector3.ZERO)
		var hit := false
		for r in rays:
			for i in 40:
				var u: float = r[3] * pow((i + 0.5) / 40.0, 2.0)
				var q: Vector3 = r[0] + r[1] * u
				if q.distance_to(q.clamp(b.position, b.end)) < u * r[2] + 0.5: hit = true; break
			if hit: break
		if hit: n += 1
		else: cut.remove_child(g); g.free()
	print("[bench] ", n, " pieces kept")

func _grab(f: String) -> void:
	RenderingServer.render_loop_enabled = true
	for k in 2: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(f)
	RenderingServer.render_loop_enabled = false
