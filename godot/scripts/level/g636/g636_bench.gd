extends "res://scripts/level_skyharbor.gd"
## g636 bench (dev, g636_bench.tscn): a lawn with a hedge and a raised bed from garden_kit, dressed by gardens_look, in
## the level's light. On lavapipe Forward+: ... -- --quality=pc --g636-out=<prefix> [--g636-only=0,2] [--no-g636]
func _physics_process(_dt: float) -> void: pass
var WAIT := 4
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	seed(5)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g636-wait="): WAIT = int(a.substr(12))
	var GL := load("res://scripts/level/gardens/gardens_look.gd")
	load("res://scripts/level/foliage375/foliage375.gd").patch_shaders()
	box(Vector3(0, -0.1, 0), Vector3(16, 0.2, 14), M.std(Color(0.42, 0.43, 0.42)))
	var K = load("res://scripts/level/gardens/garden_kit.gd").new(self)
	K.lawn(0, 0, 9.0, 7.0, 0.0)
	K.stone_path([Vector2(-4.4, 2.4), Vector2(4.4, 2.4)], 0.0)
	K.hedge(Vector2(-3.6, -3.0), Vector2(1.4, -3.0), 0.0, 1.0, 0.8)
	K.flower_bed(2.6, 0.0, 2.2, 1.6, 0.0, 0.8, true, 5.0)
	K.flush()
	GL._beds(K, K.root); GL._foliage(K, K.root); GL._surfaces(K, K.root); if_g(K); GL._grass_seed(self, K, K.root)
	load("res://scripts/level/foliage375/foliage375.gd").run(self)
	var cam := Camera3D.new(); cam.fov = 42; add_child(cam); cam.current = true
	RenderingServer.render_loop_enabled = false
	for k in 12: await get_tree().physics_frame
	var out := ""; var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g636-out="): out = a.substr(11)
		if a.begins_with("--g636-only="): only = Array(a.substr(12).split(","))
	var i := 0
	for v in [[Vector3(-0.6, 1.6, 0.2), Vector3(-1.4, 0.55, -3.0)],      # hedge, a step away
			[Vector3(3.3, 1.7, -4.6), Vector3(1.0, 0.6, -3.0)],          # hedge end
			[Vector3(1.0, 1.75, 2.0), Vector3(2.4, 0.75, 0.0)],          # bed
			[Vector3(-3.0, 1.3, 5.3), Vector3(-2.2, 0.0, 3.3)],          # lawn edge
			[Vector3(-5.6, 2.6, 5.4), Vector3(0.0, 0.3, -1.0)]]:         # the whole
		if only.is_empty() or str(i) in only:
			cam.global_position = v[0]; cam.look_at(v[1])
			RenderingServer.render_loop_enabled = true
			for k in WAIT: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, i])
			RenderingServer.render_loop_enabled = false
		i += 1
	print("BENCH DONE")
	OS.kill(OS.get_process_id())

func if_g(K) -> void: load("res://scripts/level/g636/g636.gd").lawns(K, K.root)
