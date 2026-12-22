extends Node
## life513 bench, no level: each prop before (front row) and after (back row).
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 1280x720 res://tools/life513_bench.tscn -- <out prefix> --quality=pc --draw309-pc
const P := preload("res://scripts/level/life/life_props.gd")
const X := preload("res://scripts/level/life513/life513.gd")
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); add_child(w)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.7, 0.76)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.68, 0.8); env.ambient_light_energy = 0.35; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 35, 0); sun.light_color = Color(1, 0.9, 0.78); sun.light_energy = 0.75; sun.shadow_enabled = true; w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.5, 0.47, 0.44); fl.material_override = fm; w.add_child(fl)
	for side in 2:
		X.ON = side == 1; P._meshes.clear()
		var z := -5.0 * side
		var put := func(n: Node3D, p: Vector3, yaw := 0.0): n.position = p; n.rotation.y = yaw; w.add_child(n); return n
		put.call(P.cart(), Vector3(-3.6, 0, z), 0.5); put.call(P.awning(), Vector3(-3.6, 2.7, z), 0.5)
		put.call(P.ladder(), Vector3(-1.5, 0, z), 0.6)
		var pet: Node3D = put.call(P.pet(), Vector3(0.0, 0, z), 0.6); var tl: Node3D = P.tail(); tl.position = Vector3(0, 0.3, -0.3); pet.add_child(tl)
		put.call(P.bucket(), Vector3(0.9, 0, z)); put.call(P.broom(), Vector3(1.6, 0.12, z), 0.4); put.call(P.plank(), Vector3(2.8, 0.05, z), 0.3)
		var f70: Node = load("res://scripts/level/life70/life70.gd").new(); put.call(f70._forklift(), Vector3(4.6, 0, z), 0.7); f70.free()
		print("[life513-bench] side %d ready" % side)
	var tris := 0
	for k in X._meshes: tris += (X._meshes[k] as ArrayMesh).surface_get_array_len(0) / 3; print("[life513-bench] ", k, " ", (X._meshes[k] as ArrayMesh).surface_get_array_len(0) / 3, " aabb ", (X._meshes[k] as ArrayMesh).get_aabb())
	var cam := Camera3D.new(); cam.fov = 50; w.add_child(cam); cam.make_current()
	for v in [["all", Vector3(0.4, 4.4, 5.6), Vector3(0.4, 0.2, -2.4)], ["cart_old", Vector3(-2.0, 1.7, 2.7), Vector3(-3.6, 0.8, 0)], ["cart_new", Vector3(-2.0, 1.7, -2.3), Vector3(-3.6, 0.8, -5)],
		["pet_old", Vector3(0.9, 0.9, 1.6), Vector3(0.35, 0.3, 0)], ["pet_new", Vector3(0.9, 0.9, -3.4), Vector3(0.35, 0.3, -5)]]:
		cam.position = v[1]; cam.look_at(v[2])
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, v[0]])
	get_tree().quit()
