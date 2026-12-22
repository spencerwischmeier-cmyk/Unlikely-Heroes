extends "res://scripts/level_skyharbor.gd"
## bird513 bench (dev, bird513_bench.tscn): each bird sitting, from behind and in flight, in the level's light. On lavapipe
## Forward+: ... -- --quality=pc --bird513-out=<prefix>
const B := preload("res://scripts/level/bird513/bird513.gd")
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	box(Vector3(0, -0.1, 0), Vector3(9, 0.2, 9), M.std(Color(0.5, 0.45, 0.4)))
	var x := -0.9
	for look in ["pigeon", "dove", "sparrow", "gull"]:
		for k in 3:
			var n := Node3D.new(); add_child(n); n.position = Vector3(x, 0.0 if k < 2 else 0.55, 0.0 if k != 1 else -0.6); n.rotation.y = [2.2, 0.4, 2.6][k]
			var ps := []
			for sd in [-1.0, 1.0]:
				var p := Node3D.new(); p.position = Vector3(0.09 * sd, 0.15, 0); n.add_child(p); p.rotation.z = 0.25 * sd; ps.append(p)
			var c := MeshInstance3D.new(); var m := StandardMaterial3D.new(); n.add_child(c); c.material_override = m
			m.albedo_color = { pigeon = Color(0.55, 0.57, 0.62), dove = Color(0.8, 0.78, 0.72), sparrow = Color(0.45, 0.4, 0.36), gull = Color.WHITE }[look]
			var b := { sys = "Birds377" if look == "gull" else "Life48", n = n, wl = ps[0], wr = ps[1], fwd = -1.0 }
			B.perched(b); B.show(b, k < 2)
		x += 0.6
	var cam := Camera3D.new(); cam.fov = 40; add_child(cam); cam.current = true
	var i := 0
	for v in [[Vector3(0, 0.75, 2.0), Vector3(0, 0.27, 0)], [Vector3(-0.5, 1.6, 0.9), Vector3(-0.3, 0.6, 0)], [Vector3(0.4, 0.12, 0.9), Vector3(0.3, 0.6, 0)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		for k in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--bird513-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(14), i])
		i += 1
	get_tree().quit()
