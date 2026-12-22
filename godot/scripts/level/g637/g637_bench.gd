extends "res://scripts/level_skyharbor.gd"
## g637 bench (dev, g637_bench.tscn): the bridges' stone pieces from routes_look.kit, in
## the level's light. On lavapipe Forward+: ... -- --quality=pc --g637-out=<prefix> [--g637-only=0,2] [--no-g637] --no-load506 (its loader waits for a drawn frame)
func _physics_process(_dt: float) -> void: pass
var WAIT := 4
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g637-wait="): WAIT = int(a.substr(12))
	var RL := load("res://scripts/level/routes/routes_look.gd")
	var put := func(path: String, at: Vector3, yaw := 0.0) -> void:
		var mi := MeshInstance3D.new(); mi.mesh = RL.kit(path).mesh; add_child(mi); mi.position = at; mi.rotation.y = yaw
	box(Vector3(0, -0.1, 4), Vector3(9, 0.2, 18), M.std(Color(0.42, 0.43, 0.42)))
	for i in 5: put.call("rt_parapet", Vector3(4.2, 0, -3 + i * 2), PI / 2)
	for z in [-4, 2]: put.call("rt_parapet_post", Vector3(4.2, 0, z))
	put.call("rt_lantern_gate", Vector3(0, 0, 9), PI / 2)
	put.call("rt_lamp_twin", Vector3(-3.4, 0, 0))
	for z in [-5, 5]: put.call("rt_pier", Vector3(0, 0, z))
	put.call("rt_arch", Vector3.ZERO)
	put.call("rt_lantern_pier", Vector3(0, 0, 26))
	load("res://scripts/level/lod511/lod511.gd").settle(0, true)
	var cam := Camera3D.new(); cam.fov = 42; add_child(cam); cam.current = true
	RenderingServer.render_loop_enabled = false
	for k in 12: await get_tree().physics_frame
	var out := ""; var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g637-out="): out = a.substr(11)
		if a.begins_with("--g637-only="): only = Array(a.substr(12).split(","))
	var i := 0
	for v in [[Vector3(1.0, 1.7, 0.6), Vector3(4.2, 0.5, -0.9)],         # the parapet from the deck
			[Vector3(3.0, 1.75, 3.5), Vector3(4.2, 0.75, 2.0)],          # its post and coping
			[Vector3(11.5, -2.0, 4.0), Vector3(4.4, -3.6, -0.6)],        # arch stones and cornice, from outside
			[Vector3(20.0, -6.0, 14.0), Vector3(3.0, -7.0, -1.0)],       # pier and arch
			[Vector3(-1.6, 1.4, 6.6), Vector3(-3.7, 0.35, 9.0)],         # a gateway's base
			[Vector3(13.0, -2.0, 34.0), Vector3(2.0, -6.0, 26.0)],       # the Lantern Bridge's pier
			[Vector3(-1.8, 1.3, 1.6), Vector3(-3.4, 0.3, 0.0)]]:         # a lamp's foot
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

