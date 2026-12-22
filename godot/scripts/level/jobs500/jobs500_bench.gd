extends Node3D
## jobs500 bench (dev, `res://scripts/level/jobs500/jobs500_bench.tscn`): the real side-job builders in the level's light,
## no level. On lavapipe Forward+: ... -- --jobs500-out=<png> [--no-jobs500]
class J extends "res://scripts/systems/side_jobs.gd":
	func _ready() -> void: set_process(false); set_physics_process(false)
	func _floor_at(p: Vector3, _h := 30.0) -> float: return p.y
	func _drone_snd(_on: bool) -> void: pass

func _ready() -> void:
	var M = load("res://scripts/main.gd").new()
	M._build_environment()
	for c in M.get_children(): M.remove_child(c); add_child(c)
	(M.env as Environment).sdfgi_enabled = false; (M.env as Environment).volumetric_fog_enabled = false
	M.free()
	var f := MeshInstance3D.new(); var fm := BoxMesh.new(); fm.size = Vector3(40, 0.2, 40); f.mesh = fm; f.position.y = -0.1
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.5, 0.45, 0.4); f.material_override = m; add_child(f)
	var j := J.new(); add_child(j); j._mats(); j.root = Node3D.new(); add_child(j.root)
	j.lay = { cams = { npc = Vector3(-2.2, 0, 0), npc_yaw = 0.25, cams = [{ pos = Vector3(-0.9, 0.5, 0.4) }, { pos = Vector3(0.1, 1.15, -0.2), h = 1.15 }] }, courier = { path = [Vector3(1.75, 1.1, 0)] } }
	j._build_npc(); j._build_cams(); j._build_drone()
	for c in j.cams: c.global_position.y = 0.0 if c.index == 0 else 1.15
	j.cams[0].head_n.rotation.y = 0.5; j.cams[1].head_n.rotation.y = -0.7; j.drone.rotation.y = 0.5
	for r in j.drone_rotors: r.rotation.y = randf() * 3.0
	var cam := Camera3D.new(); cam.fov = 38; add_child(cam); cam.current = true
	var n := 0
	for i in 60: await get_tree().process_frame
	for v in [[Vector3(-0.1, 1.5, 5.6), Vector3(-0.1, 0.75, 0)], [Vector3(-0.3, 1.2, 2.2), Vector3(-0.4, 0.8, 0)], [Vector3(2.9, 1.75, 1.9), Vector3(1.75, 0.95, 0)], [Vector3(0.6, 1.9, -2.0), Vector3(-0.3, 0.9, 0)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		for i in 24: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--jobs500-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(14), n])
		n += 1
	get_tree().quit()
