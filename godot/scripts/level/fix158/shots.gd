extends Node
## `--fix158-shots=<prefix>` (xvfb-run, gl_compatibility): stills of Depot bays 1-3 (add --no-clutter151 for the "before").
var prefix := ""
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	for i in 700:   # let the late panic spawns land and the sweeps run
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	Game.input_locked = true
	var pl = Game.player
	pl.set_physics_process(false)
	var views := [[Vector3(92, 3.0, 36.5), Vector3(114, 1.2, 39.5), "bay1"], [Vector3(92, 4.0, 18.0), Vector3(106, 0.8, 19.0), "bay2"],
		[Vector3(131, 3.2, 38.0), Vector3(146, 1.0, 29.0), "bay3_berth"], [Vector3(118, 3.0, 40.0), Vector3(122, 0.5, 33.0), "bay3_steps"]]
	if OS.get_cmdline_user_args().has("--fix158-dump"):
		for n in get_tree().root.find_children("*", "Node3D", true, false):
			var n3 := n as Node3D
			if n3 is MeshInstance3D and not (n3 as MeshInstance3D).mesh is QuadMesh: continue
			if n3 is MultiMeshInstance3D or n3 is CollisionShape3D: continue
			var d := n3.global_position - Vector3(100, 0, 17)
			if absf(d.x) < 8 and absf(d.z) < 8 and absf(d.y) < 6 and n3.get_class() in ["MeshInstance3D", "Decal", "GPUParticles3D"]:
				print("[fix158-dump] ", n3.get_class(), " ", n3.get_path(), " vis ", n3.is_visible_in_tree(), " ", n3.global_position.snapped(Vector3.ONE * 0.1))
	var cam := Camera3D.new(); cam.fov = 70.0; add_child(cam)
	for v in views:
		cam.global_position = v[0]; cam.look_at(v[1]); cam.make_current()
		if Game.hud != null: Game.hud.visible = false
		for i in 60:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, v[2]])
		print("[fix158-shots] saved ", v[2])
	get_tree().quit()
