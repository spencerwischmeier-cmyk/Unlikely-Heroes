extends Node
## haze577 bench, no level: a 7 m smoke puff and a 4.5 m mist puff standing in a floor and a wall, as the PC's own renderer draws
## them; left with the old soft edge, right with the new one.
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 1600x900 res://tools/haze577_bench.tscn -- <out.png> --quality=pc
const X := preload("res://scripts/level/haze577/haze577.gd")
const A4 := preload("res://scripts/level/env402/env402_air.gd")

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	var w := Node3D.new(); add_child(w)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.5, 0.6, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.68, 0.8); env.ambient_light_energy = 0.5; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 25, 0); sun.light_color = Color(1, 0.9, 0.78); w.add_child(sun)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.2, 0.18, 0.18)
	_box(w, Vector3(60, 0.2, 60), Vector3(0, -0.1, 0), fm); _box(w, Vector3(0.4, 4, 5), Vector3(0, 2, 0), fm)
	for side in 2:
		var x := -5.0 + side * 10.0
		var sm := ShaderMaterial.new(); sm.shader = X.SMOKE
		if side: sm.set_shader_parameter("soft_k", X.SHARE)
		_puff(w, Vector3(x - 0.8, 1.4, -3.5), Vector2(2.8, 2.8), 2.6, sm, Color(0.85, 0.83, 0.8, 0.7))
		var mm := A4.wisp_mat().duplicate() as StandardMaterial3D
		mm.proximity_fade_enabled = true; mm.proximity_fade_distance = 4.5 * X.SHARE if side else 0.39
		_puff(w, Vector3(x + 0.8, 0.9, 2.2), Vector2(2.8, 2.8), 1.6, mm, Color(0.97, 0.98, 1.0, 0.42))
	var cam := Camera3D.new(); cam.fov = 60; w.add_child(cam); cam.position = Vector3(0, 2.4, 11.5); cam.look_at(Vector3(0, 1.1, 0)); cam.make_current()
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()

func _box(w: Node3D, size: Vector3, at: Vector3, m: Material) -> void:
	var b := BoxMesh.new(); b.size = size
	var mi := MeshInstance3D.new(); mi.mesh = b; mi.material_override = m; mi.position = at; w.add_child(mi)

## one still puff, drawn as the particle systems draw theirs
func _puff(w: Node3D, at: Vector3, size: Vector2, k: float, m: Material, c: Color) -> void:
	var q := QuadMesh.new(); q.size = size
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * k), at)); mm.set_instance_color(0, c); mm.set_instance_custom_data(0, Color(0.4, 0.6, 0, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; w.add_child(mi)
