extends "res://scripts/level_skyharbor.gd"
## ride503 bench (dev, ride503_bench.tscn): the level's own builders for hooks, pads, decks and ledges, with no level round
## them. On lavapipe Forward+: ... -- --quality=pc --ride503-out=<prefix> [--no-ride503]
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	box(Vector3(0, -0.1, 0), Vector3(24, 0.2, 14), M.std(Color(0.5, 0.45, 0.4)), false)
	hook(Vector3(0, 3, 0)); bounce_pad(Vector3(5, 0, 0), 10.0)
	moving_platform(Vector3(20, 4, 0), Vector3(20, 4, -6), 8.0)
	ledge(30, 0, 2.6, 2.6, 4.0); sky_pad(35, 0, 3, 3, 4.0)
	var P := preload("res://scripts/level/plat173/plat173.gd").new(); P.L = self; add_child(P)
	var cam := Camera3D.new(); cam.fov = 40; add_child(cam); cam.current = true
	get_viewport().disable_3d = true
	for k in 30: await get_tree().process_frame
	print("[ride503] built")
	var n := 0
	for v in [[Vector3(1.6, 2.2, 3.6), Vector3(0, 3.5, 0)], [Vector3(6.2, 1.5, 2.9), Vector3(5, 0.1, 0)], [Vector3(24.0, 2.6, 6.0), Vector3(20, 3.6, 0)], [Vector3(32.5, 2.6, 7.5), Vector3(32.5, 3.1, 0)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		get_viewport().disable_3d = false
		for k in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--ride503-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(14), n])
		print("[ride503] ", n); n += 1
	get_tree().quit()
