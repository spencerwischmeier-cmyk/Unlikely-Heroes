extends "res://scripts/level_skyharbor.gd"
## g656 bench (dev, g656_bench.tscn): a market stair, the halt's ramp and the kerbs, in the level's light. Forward+ on lavapipe:
## ... -- --quality=pc --no-load506 --g656-out=<prefix> [--g656-only=0,2] [--no-g656]
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	const TK := preload("res://scripts/level/terrace/tkit.gd")
	const G := preload("res://scripts/level/g656/g656.gd")
	var floor_ := M.std(Color(0.42, 0.43, 0.42)); var rust := M.worn("paint", Color(0.62, 0.38, 0.24), 0.2, 0.5, 0.75, 0.0); var stone := M.std(Color(0.66, 0.6, 0.52), 0.0, 0.85)
	box(Vector3(0, -0.1, 0), Vector3(24, 0.2, 24), floor_)
	TK.begin(self)
	TK.stairs(Vector3(-3, 0, -3), Vector3(-3, 1.8, 0.8), 2.5)
	if G.ON: G.trim(TK, Vector3(0, 0.3, 4), Vector3(8.2, 0.16, 0.2))
	else: TK.add(TK.box_mesh(), TK.mat("brass"), TK.tf(Vector3(0, 0.3, 4), Vector3(8.2, 0.16, 0.2)), false)
	TK.flush()
	preload("res://scripts/level/areas/w_routes.gd")._ramp(self, Vector3(1, 0, -4), Vector3(1, 3.0, 2.2), 2.0, M.deck(Color(0.78, 0.78, 0.8)))
	for k in [["terrace", stone, Vector3(5, 0.2, 0), Vector3(0.3, 0.22, 7)], ["junk_halt", rust, Vector3(8, 0.2, 0), Vector3(0.3, 0.22, 7)]]:
		var b := box(k[2], k[3], k[1], false); G.kerb(b, k[0])
	var cam := Camera3D.new(); cam.fov = 42; add_child(cam); cam.current = true
	RenderingServer.render_loop_enabled = false
	for k in 6: await get_tree().physics_frame
	var out := ""; var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g656-out="): out = a.substr(11)
		if a.begins_with("--g656-only="): only = Array(a.substr(12).split(","))
	var i := 0
	for v in [[Vector3(-1.2, 1.9, -5.4), Vector3(-3.0, 0.5, -2.0)], [Vector3(-2.4, 1.1, -3.9), Vector3(-3.0, 0.3, -2.4)],
			[Vector3(2.8, 1.9, -5.6), Vector3(1.0, 0.7, -2.6)], [Vector3(4.2, 0.6, -2.5), Vector3(1.0, 1.5, 0.2)],
			[Vector3(6.4, 1.2, -4.6), Vector3(5.0, 0.2, -2.0)], [Vector3(9.3, 1.2, -4.6), Vector3(8.0, 0.2, -2.0)], [Vector3(1.0, 1.2, 5.6), Vector3(-0.3, 0.3, 4.0)]]:
		if only.is_empty() or str(i) in only:
			cam.global_position = v[0]; cam.look_at(v[1])
			RenderingServer.render_loop_enabled = true
			for k in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, i])
			RenderingServer.render_loop_enabled = false
		i += 1
	print("BENCH DONE")
	OS.kill(OS.get_process_id())
