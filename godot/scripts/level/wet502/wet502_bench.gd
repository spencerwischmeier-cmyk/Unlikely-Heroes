extends Node
## wet502 bench, no level: each puddle kind before (left) and after (right) on a tiled floor under the level's sky, from three heights.
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 1280x720 res://tools/wet502_bench.tscn -- <out prefix>
const K44 := preload("res://scripts/level/react/react44_props.gd")
const L52 := preload("res://scripts/level/yard/look52_kit.gd")
const X := preload("res://scripts/level/wet502/wet502.gd")
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); add_child(w)
	var env := Environment.new(); env.background_mode = Environment.BG_SKY
	var sky := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky_skyharbor.gdshader"); sky.sky_material = sm; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-32, 140, 0); sun.light_color = Color(1, 0.86, 0.7); sun.shadow_enabled = true; w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.roughness = 0.85; fm.uv1_scale = Vector3(30, 30, 1)
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64: for x in 64: img.set_pixel(x, y, Color(0.3, 0.29, 0.28) if x < 3 or y < 3 else Color(0.5, 0.42, 0.36).lerp(Color(0.42, 0.36, 0.33), float((x * 7 + y * 13) % 11) / 11.0))
	img.generate_mipmaps(); fm.albedo_texture = ImageTexture.create_from_image(img); fl.material_override = fm; w.add_child(fl)
	for i in 4:
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.6, 2.4, 0.6); b.mesh = bm; b.position = Vector3(-6 + i * 4, 1.2, -9); w.add_child(b)
	var x: Node = X.new()
	var disc := CylinderMesh.new(); disc.top_radius = 1.0; disc.bottom_radius = 1.0; disc.height = 0.012; disc.radial_segments = 16
	var L64 = load("res://scripts/level/look64/look64.gd")
	var row := 0
	for e in [["disc", disc, K44.mat("puddle"), Vector3(1.2, 1, 0.9)], ["oil", disc, K44.mat("oil"), Vector3(1.2, 1, 0.9)], ["decal", L64._flat(), L64._decal("puddle"), Vector3(2.8, 1, 2.0)], ["row", L52.puddle_mesh(0), L52.puddle_mat(), Vector3(1.3, 1, 1.3)]]:
		for side in 2:
			var m: GeometryInstance3D
			if e[0] == "decal":
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = e[1]; mm.instance_count = 1
				mm.set_instance_transform(0, Transform3D()); mm.set_instance_color(0, Color(0.34, 0.46, 0.58, 0.85))
				m = MultiMeshInstance3D.new(); m.multimesh = mm
			else: m = MeshInstance3D.new(); m.mesh = e[1] if e[0] != "row" or side == 0 else x._plane()
			m.material_override = e[2]; m.scale = e[3]; m.rotation.y = 0.4
			m.position = Vector3(-5.2 + row * 3.4, 0.012, 1.8 - side * 3.6); w.add_child(m)      # before in front, after behind
			if side == 1: RenderingServer.instance_geometry_set_material_override(m.get_instance(), x._mat(e[0], 3).get_rid())
		row += 1
	var cam := Camera3D.new(); cam.fov = 60; w.add_child(cam); cam.make_current()
	for v in [["high", Vector3(0, 7, 7)], ["eye", Vector3(0, 2.6, 7.5)], ["low", Vector3(0, 1.0, 7)]]:
		cam.position = v[1]; cam.look_at(Vector3(0, 0, -0.4))
		for i in 12: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, v[0]])
	x.free(); get_tree().quit()
