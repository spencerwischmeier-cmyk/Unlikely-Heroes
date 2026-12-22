extends "res://scripts/level_skyharbor.gd"
## rail507 bench (dev, rail507_bench.tscn): one grind rail from the level's own builder. On lavapipe Forward+:
## ... -- --quality=pc --rail507-out=<prefix> [--no-rail507]
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	var t0 := Time.get_ticks_usec()
	rail([Vector3(0, 2, 0), Vector3(4, 2.6, -4), Vector3(9, 4, -7), Vector3(16, 4.4, -8), Vector3(24, 3.6, -6)])
	print("[rail507] built in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var c: Curve3D = rails[0].curve
	var cam := Camera3D.new(); cam.fov = 50; add_child(cam); cam.current = true
	get_viewport().disable_3d = true
	for k in 30: await get_tree().process_frame
	var n := 0; var p4 := c.sample_baked(4.0)
	for v in [[Vector3(-1.6, 3.0, 2.2), Vector3(3, 2.3, -3)], [Vector3(-0.9, 2.2, 0.7), Vector3(0.3, 2.0, -0.2)], [p4 + Vector3(-0.3, 0.5, 2.0), p4 + Vector3(0, -0.1, 0)], [c.sample_baked(9.0) + Vector3(-1.4, 1.5, 1.6), c.sample_baked(12.0)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		get_viewport().disable_3d = false
		for k in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--rail507-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(14), n])
		n += 1
	get_tree().quit()
