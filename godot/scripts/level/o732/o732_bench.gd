extends SceneTree
## Forward+ check of o732: `godot --path . -s res://scripts/level/o732/o732_bench.gd --rendering-method forward_plus --resolution 1280x720 -- --quality=pc --no-title --o732-out=<folder>`
## Shot pairs (<shot>_on.png, <shot>_off.png) with the draw calls of the picture and the shadow pass.
var out := ""

func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o732-out="): out = a.trim_prefix("--o732-out=")
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	# (loaded here: a -s script is read before the game's autoloads are there)
	var TK = load("res://scripts/level/terrace/tkit.gd"); var O732 = load("res://scripts/level/o732/o732.gd")
	var DN = load("res://scripts/level/dangle687/dangle687.gd"); var M500 = load("res://scripts/level/mat500/mat500.gd")
	var w := Node3D.new(); root.add_child(w)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 35, 0); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 160; w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.66, 0.75)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.65, 0.75); w.add_child(env)
	var cam := Camera3D.new(); cam.fov = 70; cam.far = 900; w.add_child(cam); cam.make_current()
	var floor_ := MeshInstance3D.new(); floor_.mesh = PlaneMesh.new(); floor_.mesh.size = Vector2(600, 600); floor_.position.y = -9; w.add_child(floor_)
	var spike: Mesh = DN.spike(_cone())
	for on in [true, false]:
		O732.ON = on
		var h := Node3D.new(); w.add_child(h)
		# 1. squares: the real spike, cut by the real code, once without and once with a shadow
		var r := RandomNumberGenerator.new(); r.seed = 7
		var m := MultiMeshInstance3D.new(); m.name = "UnderSpikes"; m.multimesh = MultiMesh.new(); m.multimesh.transform_format = MultiMesh.TRANSFORM_3D; m.multimesh.use_colors = true
		m.multimesh.mesh = spike; m.multimesh.instance_count = 400
		var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; m.material_override = mat
		for i in 400:
			m.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(2, r.randf_range(2, 6), 2)), Vector3(r.randf_range(-120, 120), 0, r.randf_range(-260, 0))))
			m.multimesh.set_instance_color(i, Color(0.6, 0.45, 0.35).lerp(Color(0.4, 0.4, 0.45), r.randf()))
		h.add_child(m)
		var cutter: Node = DN.new(); cutter._cut(m); cutter.free()
		for n in h.get_children(): if n is MultiMeshInstance3D: n.cast_shadow = 1
		# 2. strands: the terrace's own places
		var wall := MeshInstance3D.new(); wall.mesh = BoxMesh.new(); wall.mesh.size = Vector3(40, 6, 0.4); wall.position = Vector3(0, 201, 299.7); h.add_child(wall)
		var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.72, 0.56, 0.42); wall.material_override = wm
		var by := {}
		for i in 26:
			var len_m := 0.8 + r.randf() * 2.2; var wid := 0.35 + r.randf() * 0.3
			var sm: Mesh = M500.strand(len_m, wid)
			if not by.has(sm): by[sm] = []
			by[sm].append([Transform3D(Basis.from_scale(Vector3(wid, len_m, 1)), Vector3(-5.0 + i * 0.4, 202.5, 300.1)), Color(0.3, 0.58, 0.24).lerp(Color(0.5, 0.75, 0.3), r.randf())])
		for sm: Mesh in by:
			var g := MultiMeshInstance3D.new(); g.multimesh = MultiMesh.new(); g.multimesh.transform_format = MultiMesh.TRANSFORM_3D; g.multimesh.use_colors = true
			g.multimesh.mesh = sm; g.multimesh.instance_count = by[sm].size(); g.material_override = TK.mat("flutter_soft")
			for i in by[sm].size(): g.multimesh.set_instance_transform(i, by[sm][i][0]); g.multimesh.set_instance_color(i, by[sm][i][1])
			h.add_child(g)
		print("[o732b] %s: %d strand meshes, %d far stand-ins" % ["on" if on else "off", by.size(), h.get_children().filter(func(n): return String(n.name).begins_with(O732.NAME)).size()])
		for s in [["under_near", Vector3(0, -3, 0), Vector3(0, -1, -100)], ["under_far", Vector3(0, 5, 110), Vector3(0, -2, -100)], ["vines", Vector3(0, 201.6, 305), Vector3(0, 201.3, 300)], ["vines_close", Vector3(-2, 201.6, 302), Vector3(-2, 201.4, 300)]]:
			cam.look_at_from_position(s[1], s[2]); Engine.time_scale = 0.0
			for k in 4: await process_frame
			await RenderingServer.frame_post_draw
			var v := root.get_viewport_rid()
			print("[o732b] %s_%s picture %d draws %d tris, shadow %d draws %d tris" % [s[0], "on" if on else "off", _n(v, 0, 2), _n(v, 0, 1), _n(v, 1, 2), _n(v, 1, 1)])
			root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [s[0], "on" if on else "off"]))
		h.queue_free(); await process_frame
	quit()

func _n(v: RID, pass_: int, what: int) -> int: return RenderingServer.viewport_get_render_info(v, pass_, what)

func _cone() -> Mesh:
	var c := CylinderMesh.new(); c.top_radius = 0.5; c.bottom_radius = 0.03; c.height = 1.0; c.radial_segments = 5; c.rings = 2
	var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c.get_mesh_arrays()); return a
