extends Node3D
## use501 bench (dev, use501_bench.tscn): the real hazard pieces in the level's light, no level: every cover look, two hanging
## crates, the counterweight and the junction. On lavapipe Forward+: ... -- --use501-out=<prefix> [--no-use501]
const K := preload("res://scripts/level/hazards/kinds.gd")
const P := preload("res://scripts/level/hazards/pylon_kinds.gd")
func _ready() -> void:
	var M = load("res://scripts/main.gd").new()
	M._build_environment()
	for c in M.get_children(): M.remove_child(c); add_child(c)
	(M.env as Environment).sdfgi_enabled = false; (M.env as Environment).volumetric_fog_enabled = false
	M.free()
	var f := MeshInstance3D.new(); var fm := BoxMesh.new(); fm.size = Vector3(60, 0.2, 60); f.mesh = fm; f.position.y = -0.1
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.5, 0.45, 0.4); f.material_override = m; add_child(f)
	var i := 0
	for th in ["junk", "plaza", "docks", "terrace", "yard", "pylon"]:
		_add(K.Cover.new(), th, Vector3((i % 3) * 3.0 - 3.0, 0, (i / 3) * -2.2), 0.35); i += 1
	_add(K.HangingCargo.new(), "plaza", Vector3(20, 0, 0)); _add(K.HangingCargo.new(), "docks", Vector3(26, 0, 0)); _add(P.Counterweight.new(), "pylon", Vector3(32, 0, 0))
	_add(P.CableJunction.new(), "pylon", Vector3(-20, 0, 0), 0.5)
	var cam := Camera3D.new(); cam.fov = 40; add_child(cam); cam.current = true
	get_viewport().disable_3d = true
	for k in 30: await get_tree().process_frame
	print("[use501] built")
	var n := 0
	for v in [[Vector3(-0.6, 2.2, 5.6), Vector3(0, 0.4, -0.9)], [Vector3(-2.0, 1.3, 2.4), Vector3(-1.5, 0.5, 0)], [Vector3(27.5, 3.0, 12.0), Vector3(24.8, 3.6, 0)], [Vector3(-18.6, 1.5, 2.0), Vector3(-20, 0.6, 0)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		get_viewport().disable_3d = false
		for k in 10: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--use501-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(13), n])
		print("[use501] ", n); n += 1
	get_tree().quit()

func _add(h: Node3D, th: String, at: Vector3, yaw := 0.0) -> void:
	h.setup(null, "bench", th); h.position = at; h.rotation.y = yaw; add_child(h); h.set_process(false); h.set_physics_process(false)
