extends SceneTree
## g641 bench, no level: one still card per colour of chaos.gd's flames, embers and smoke; prints the written and the drawn colour.
##   xvfb-run godot --path . --rendering-method forward_plus -s res://scripts/level/g641/g641_bench.gd -- --quality=pc [--no-g641] [--out=x.png]
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	root.size = Vector2i(900, 400)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.0, 0.0, 0.0); env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var ch: Node3D = load("res://scripts/level/layout/chaos.gd").new()
	ch.fire(Vector3.ZERO, 1.0, false); ch.smoke(Vector3.ZERO, 1.0, true); ch.smoke(Vector3.ZERO, 1.0, false)
	var row := 0; var spots := []
	for c in ch.get_children():
		if not (c is GPUParticles3D): continue
		var m: Material = c.draw_pass_1.material.duplicate()
		var g: Gradient = (c.process_material.color_ramp as GradientTexture1D).gradient
		if m is ShaderMaterial and "fire" in m.shader.resource_path:
			m.set_shader_parameter("intensity", 1.0); m.set_shader_parameter("whiten", 0.0)
		elif m is ShaderMaterial: m.set_shader_parameter("ember", 0.0); m.set_shader_parameter("soft_k", 0.5)
		else:
			m.albedo_color = Color.WHITE
		for i in g.colors.size():
			if g.colors[i].a < 0.3: continue
			var q := QuadMesh.new(); q.size = Vector2(1, 1)
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = 1
			var at := Vector3(-3.5 + i * 1.6, 2.0 - row * 1.2, 0)
			mm.set_instance_transform(0, Transform3D(Basis(), at)); var col := g.colors[i]; col.a = 1; mm.set_instance_color(0, col); mm.set_instance_custom_data(0, Color(0, 0.6, 0, 0))
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; w.add_child(mi)
			spots.append(["%s %d" % [["flame","embers","dark smoke","light smoke"][row], i], g.colors[i], at])
		row += 1
	var cam := Camera3D.new(); w.add_child(cam); cam.position = Vector3(0, 0, 6); cam.fov = 60; cam.current = true
	for i in 8: await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	for s in spots:
		var p := cam.unproject_position(s[2] + Vector3(0, -0.12, 0)); p *= Vector2(im.get_size()) / root.get_visible_rect().size; var c := im.get_pixelv(p)
		print("[one] %-14s written %s drawn %s" % [s[0], (s[1] as Color).to_html(false), c.to_html(false)])
	for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): im.save_png(a.substr(6))
	quit()
