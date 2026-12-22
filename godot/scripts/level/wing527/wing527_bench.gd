extends "res://scripts/level_skyharbor.gd"
## wing527 bench (dev, wing527_bench.tscn): garden_life's own butterflies, koi and pollinator drone, held still, in the
## level's light. On lavapipe Forward+: ... -- --quality=pc --wing527-out=<prefix> [--no-wing527]
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	box(Vector3(0, -0.1, 0), Vector3(9, 0.2, 9), M.std(Color(0.35, 0.45, 0.4)))
	var G = load("res://scripts/level/gardens/garden_life.gd").new(); add_child(G); G.set_process(false)
	for i in 5:
		G.add_butterfly(Vector3.ZERO)
		var b: Dictionary = G.butterflies[i]
		b.n.position = Vector3(-0.7 + i * 0.35, 0.35 + 0.08 * (i % 2), 0); b.n.rotation = Vector3(0.35, 0.5 * i, 0)
		b.wings[0].rotation.z = -0.35 + 0.1 * i; b.wings[1].rotation.z = 0.35 - 0.1 * i
	for i in 4:
		G.add_koi(Vector3.ZERO, 1.0)
		G.koi[i].n.position = Vector3(2.2 + i * 0.4, 0.15, 0); G.koi[i].n.rotation.y = 0.5 + i * 0.6; G.koi[i].tail.rotation.y = 0.3
	G.add_drone([Vector3(-2.6, 0.7, 0), Vector3(-3, 0.7, 0)])
	G.drones[0].n.rotation.y = 2.5
	var cam := Camera3D.new(); cam.fov = 35; add_child(cam); cam.current = true
	var i := 0
	for v in [[Vector3(0, 0.95, 1.7), Vector3(0, 0.37, 0)], [Vector3(2.8, 1.5, 1.4), Vector3(2.8, 0.1, 0)], [Vector3(-2.5, 1.1, 1.8), Vector3(-2.6, 0.68, 0)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		for k in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--wing527-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(14), i])
		i += 1
	get_tree().quit()
