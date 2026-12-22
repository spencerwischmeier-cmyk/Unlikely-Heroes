extends "res://scripts/level_skyharbor.gd"
## plot532 bench (dev, plot532_bench.tscn): garden_kit's own lamp, hive, bed, pots, gear and path, in the
## level's light. On lavapipe Forward+: ... -- --quality=pc --plot532-out=<prefix> [--no-plot532]
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	box(Vector3(0, -0.1, 0), Vector3(9, 0.2, 9), M.std(Color(0.35, 0.45, 0.4)))
	var K = load("res://scripts/level/gardens/garden_kit.gd").new(self)
	K.garden_lamp(Vector3(-2.6, 0, 0)); K.hive(Vector3(0, 0, 0), 1.1, 2.2)
	K.flower_bed(3.0, 0, 3.0, 1.1, 0, 0.55); K.garden_tools(Vector3(0, 0, 3.4)); K.pots(Vector3(2.6, 0, 1.6), 3, 0.45)
	K.stone_path([Vector2(-3.5, 2.5), Vector2(-1.2, 2.5)], 0.0); K.flush()
	var cam := Camera3D.new(); cam.fov = 35; add_child(cam); cam.current = true
	var i := 0
	for v in [[Vector3(-1.2, 3.3, 1.9), Vector3(-1.75, 3.55, 0)], [Vector3(0.4, 1.9, 4.2), Vector3(0, 1.25, 0)], [Vector3(2.4, 1.5, 3.2), Vector3(2.7, 0.35, 0.8)], [Vector3(0.1, 1.3, 5.4), Vector3(-0.05, 0.4, 3.0)], [Vector3(-2.2, 1.1, 4.1), Vector3(-2.4, 0.05, 2.5)], [Vector3(-1.4, 1.2, 3.2), Vector3(-2.4, 0.9, 0)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		for k in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--plot532-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(14), i])
		i += 1
	get_tree().quit()
