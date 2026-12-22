extends SceneTree
## g643 shimmer check (dev only), on real Forward+ without TAA: how much a prop's own pixels flicker when the camera drifts by parts of
## a pixel. Every place on the prop should look the same in each of the 12 pictures; `flicker` is the average spread of a pixel (0 to 255).
##   xvfb-run -a godot --path godot --rendering-method forward_plus -s res://scripts/level/g643/g643_shimmer.gd -- --quality=pc [--no-grit605 --no-sack607] [--g643-only=<name>]
const SZ := Vector2i(384, 240)
var cam: Camera3D
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	root.size = SZ
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	cam = Camera3D.new(); w.add_child(cam); cam.current = true
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(35.0)) * SZ.y / 1080.0))      # 1080p pixels at 70 degrees
	root.use_taa = false; root.msaa_3d = Viewport.MSAA_2X
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g643-only="): only = a.get_slice("=", 1)
	for k in ["rubble", "sandbags"]:
		if only != "" and only != k: continue
		var mi := MeshInstance3D.new(); mi.mesh = load("res://scripts/level/layout/chaos.gd").mesh_of(k); mi.lod_bias = 128.0; w.add_child(mi)
		var c := mi.mesh.get_aabb().get_center()
		for i in 5: await process_frame
		for d: float in [3.0, 6.0, 10.0, 16.0, 26.0, 42.0]:
			cam.position = c + Vector3(0.35, 0.3, 1.0).normalized() * d; cam.look_at(c); cam.reset_physics_interpolation()
			var b := cam.basis; var px := deg_to_rad(cam.fov) / SZ.y
			mi.visible = false; var bare: PackedByteArray = (await _pic()).get_data(); mi.visible = true
			var ims := []
			for i in 12:
				cam.basis = b * Basis(Vector3.UP, px * (fposmod(i * 0.754877, 1.0) - 0.5)) * Basis(Vector3.RIGHT, px * (fposmod(i * 0.569840, 1.0) - 0.5))
				ims.append((await _pic()).get_data())
			var sum := 0.0; var n := 0
			for y in range(1, SZ.y - 1):
				for x in range(1, SZ.x - 1):
					var q := (y * SZ.x + x) * 3; var whole := true
					for o in [0, 3, -3, SZ.x * 3, -SZ.x * 3]:      # inside the prop, not its outline
						if absi(ims[0][q + o] - bare[q + o]) + absi(ims[0][q + o + 1] - bare[q + o + 1]) + absi(ims[0][q + o + 2] - bare[q + o + 2]) < 12: whole = false; break
					if not whole: continue
					var m := 0.0; var s2 := 0.0
					for im in ims: var v: float = 0.3 * im[q] + 0.59 * im[q + 1] + 0.11 * im[q + 2]; m += v; s2 += v * v
					m /= 12.0; sum += sqrt(maxf(0.0, s2 / 12.0 - m * m)); n += 1
			print("[g643] %-9s %4.0f m  flicker %.2f  (%d pixels)" % [k, d, sum / maxf(1, n), n])
		mi.queue_free()
	quit()
func _pic() -> Image:
	await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); return im
