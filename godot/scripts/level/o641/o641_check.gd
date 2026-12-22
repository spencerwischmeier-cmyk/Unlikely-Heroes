extends SceneTree
## The fade itself, in the PC renderer without the level: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path .
## --rendering-method forward_plus --rendering-driver vulkan -s res://scripts/level/o641/o641_check.gd -- --quality=pc [--o641-out=<dir>]`.
## Two groups 30 m across with the level's worn steel and a glow, one pair as it was and one through o641's own code, a camera backing
## off past their 160 m: how much of each is left at each step. As it was: all, then nothing. With o641: less and less, no jump. (Steps in shares of the nearest picture.)
const END := 160.0
func _init() -> void:
	await process_frame
	var O = load("res://scripts/level/o641/o641.gd"); var out := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o641-out="): out = a.get_slice("=", 1)
	var worn: Material = load("res://scripts/level/yard/arena_look.gd").steel_mat("yellow", false); var glow := StandardMaterial3D.new(); glow.albedo_color = Color.BLACK; glow.emission_enabled = true; glow.emission = Color(1, 0.6, 0.15)
	print("[o641-check] steel is %s" % ((worn as ShaderMaterial).shader.resource_path if worn is ShaderMaterial else worn.get_class()))
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.2, 0.3, 0.5); root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.5, 0); sun.shadow_enabled = true; root.add_child(sun)
	var host := Node3D.new(); root.add_child(host); var o: Node = O.new(); host.add_child(o); o.set_process(false); var bad := 0
	for kind in 2:
		var gs := []
		for side in 2:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = BoxMesh.new(); mm.instance_count = 5
			for i in 5: mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(3, 8, 3)), Vector3((i - 2) * 7, 0, 0)))
			var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.material_override = [worn, glow][kind]; g.visibility_range_end = END; g.visibility_range_end_margin = 16.0; g.visible = false
			host.add_child(g); gs.append(g)
		if kind == 0: gs[1].cast_shadow = 1
		o._fade641(gs[1])
		var cam := Camera3D.new(); cam.fov = 20.0; cam.far = 600.0; root.add_child(cam); cam.make_current(); var v := root
		var left := [[], []]
		for d in [120, 130, 136, 140, 144, 148, 152, 156, 159, 161, 170, 180]:
			cam.position = Vector3(0, 0, d)
			for side in 2:
				gs[side].visible = true
				for k in 4: await RenderingServer.frame_post_draw
				var im := v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var bg := im.get_pixel(2, 2); var s := 0.0; var n := 0
				for x in range(im.get_width() / 2 - 12, im.get_width() / 2 + 12, 2):
					for y in range(im.get_height() / 2 - 8, im.get_height() / 2 + 8, 2): var c := im.get_pixel(x, y); s += absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b); n += 1
				left[side].append(snappedf(s / n, 0.01)); gs[side].visible = false
				if out != "": im.save_png("%s/%d_%d_%d.png" % [out, kind, side, d])
		for side in 2:
			var top := 0.0
			for k in range(1, left[side].size()): top = maxf(top, (left[side][k - 1] - left[side][k]) / left[side][0])
			print("[o641-check] %s %s: %s, largest step %.0f%%" % [["steel", "glow"][kind], ["as it was", "o641"][side], left[side], top * 100.0])
			if side == 1 and top > 0.25 or side == 0 and top < 0.7: bad += 1
	print("[o641-check] %s" % ("ALL PASS" if bad == 0 else "FAILED")); quit(bad)
