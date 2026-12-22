extends SceneTree
## g658, test only: draws the corners g658_dump.gd saved, on Forward+ with the game's own sun, sky and picture settings, without and with
## the light pools side by side.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method forward_plus --rendering-driver vulkan \
##     -s scripts/level/g658/g658_bench.gd -- --quality=pc --in=<file.scn> --out=<png> [--wall=n]
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	root.size = Vector2i(720, 540); root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var arg := {}
	for a in OS.get_cmdline_user_args():
		if a.contains("="): arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	if RenderingServer.global_shader_parameter_get_type(&"wind225") == RenderingServer.GLOBAL_VAR_TYPE_MAX: RenderingServer.global_shader_parameter_add(&"wind225", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new(); mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var s: Node3D = (ResourceLoader.load(arg["--in"], "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate(); w.add_child(s)
	for g in s.get_children():                         # far islands and clouds: not what this looks at
		if g is GeometryInstance3D and g.get_aabb().size.length() > 200.0: g.visible = false
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 65.0; cam.current = true
	var at: Vector3 = s.get_meta("at"); at.y -= 1.5
	cam.look_at_from_position(s.get_meta("eye") + Vector3(0, 0.6, 0), at)
	var pools := s.find_children("*", "Decal", true, false).filter(func(d): return d.has_meta("g658"))
	if arg.has("--wall"):                              # straight at the n-th pool on a wall instead
		var ws := pools.filter(func(d): return absf(d.basis.y.normalized().y) < 0.5)
		var d: Decal = ws[int(arg["--wall"]) % ws.size()]; var n := d.basis.y.normalized()
		cam.look_at_from_position(d.position + n * 3.0 + n.cross(Vector3.UP) * 1.2, d.position)
	var o := Image.create(1440, 540, false, Image.FORMAT_RGB8)
	root.scaling_3d_scale = 0.25                       # (settle small: the CPU draws this)
	for q in 14: await RenderingServer.frame_post_draw
	root.scaling_3d_scale = 1.0
	for i in 2:
		for d in pools:
			d.visible = i == 1
			if arg.has("--e"): d.emission_energy = float(arg["--e"])
		for q in 3: await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); o.blit_rect(im, Rect2i(0, 0, 720, 540), Vector2i(i * 720, 0))
	print("[g658-bench] %s: %d pools" % [arg["--in"], pools.size()])
	o.save_png(arg["--out"]); quit()
