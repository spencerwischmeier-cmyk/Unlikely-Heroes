extends Node
## g646 bench, no level: puddles by crates, a wall and a post under the game's own sky, sun and grade, without and with the mirror.
##   xvfb-run godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 res://tools/g646_bench.tscn -- <out prefix>
const K44 := preload("res://scripts/level/react/react44_props.gd")
const X := preload("res://scripts/level/wet502/wet502.gd")
const G := preload("res://scripts/level/g646/g646.gd")
func _ready() -> void: _run.call_deferred()
func _box(w: Node3D, s: Vector3, p: Vector3, c: Color, yaw := 0.0) -> void:
	var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; b.mesh = bm; b.position = p; b.rotation.y = yaw
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.7; b.material_override = m; w.add_child(b)
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); add_child(w)
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.roughness = 0.85; fm.uv1_scale = Vector3(30, 30, 1)
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64: for x in 64: img.set_pixel(x, y, Color(0.3, 0.29, 0.28) if x < 3 or y < 3 else Color(0.5, 0.42, 0.36).lerp(Color(0.42, 0.36, 0.33), float((x * 7 + y * 13) % 11) / 11.0))
	img.generate_mipmaps(); fm.albedo_texture = ImageTexture.create_from_image(img); fl.material_override = fm; w.add_child(fl)
	_box(w, Vector3(6, 2.6, 2.4), Vector3(-3.4, 1.3, -4.2), Color(0.12, 0.42, 0.44))          # container
	_box(w, Vector3(1.3, 1.3, 1.3), Vector3(1.6, 0.65, -2.2), Color(0.8, 0.45, 0.12), 0.4)     # crate
	_box(w, Vector3(0.16, 4, 0.16), Vector3(4.1, 2.0, -2.0), Color(0.1, 0.1, 0.13))            # post
	_box(w, Vector3(0.5, 1.7, 0.4), Vector3(-0.2, 0.85, 0.5), Color(0.75, 0.2, 0.15))          # someone standing in it
	for y: float in [0.5, 1.0]: _box(w, Vector3(5, 0.06, 0.06), Vector3(5.0, y, -2.4), Color(0.6, 0.95, 0.9))      # a thin railing: its mirror image must not break into dots
	for i in 4: _box(w, Vector3(0.07, 1.0, 0.07), Vector3(2.6 + 1.6 * i, 0.5, -2.4), Color(0.85, 0.85, 0.85))
	var x: Node = X.new(); w.add_child(x); x.set_process(false)
	var g: Node = G.new(); w.add_child(g)
	var disc := CylinderMesh.new(); disc.top_radius = 1.0; disc.bottom_radius = 1.0; disc.height = 0.012; disc.radial_segments = 16
	var flat = load("res://scripts/level/look64/look64.gd")._flat()
	var pieces := []
	for e in [["disc", disc, Vector3(1.3, 1, 1.0), Vector3(1.4, 0.012, -0.6)], ["oil", disc, Vector3(1.2, 1, 0.9), Vector3(4.2, 0.012, -0.8)], ["decal", flat, Vector3(3.4, 1, 2.4), Vector3(-3.4, 0.012, -1.6)], ["row", x._plane(), Vector3(1.4, 1, 1.3), Vector3(-0.4, 0.012, 0.9)]]:
		var m := MeshInstance3D.new(); m.mesh = e[1]; m.material_override = x._mat(e[0], 3); m.scale = e[2]; m.position = e[3]; m.rotation.y = 0.4; w.add_child(m)
		pieces.append([e, m])
	var cam := Camera3D.new(); cam.fov = 60; w.add_child(cam); cam.make_current()
	for on in 2:
		if on == 1: for p in pieces: g.add(p[1].mesh, p[1].global_transform, p[1].material_override)
		if on == 1 and OS.get_cmdline_user_args().has("--rings"):      # g654: rings part-way out, one starting near the rim
			var r: Array[Vector4] = [Vector4(0.1, 1.3, 0.25, 1.1), Vector4(-0.9, 1.0, 0.5, 1.1), Vector4(1.5, -0.4, 0.3, 1.0), Vector4(3.7, -0.7, 0.3, 1.0), Vector4(-3.4, -1.3, 0.35, 1.2), Vector4.ZERO]
			for m: ShaderMaterial in g.mats.values(): m.set_shader_parameter("rings", r)
			for m: ShaderMaterial in x._mats.values(): m.set_shader_parameter("rings", r)
		for v in [["eye", Vector3(0.4, 2.2, 5.6)], ["low", Vector3(0.2, 0.9, 5.0)], ["far", Vector3(0.4, 2.6, 13.5)], ["near", Vector3(0.9, 1.9, 3.2)]]:
			cam.position = v[1]; cam.look_at(Vector3(0, 0.3, -1.2))
			for i in 14: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [out, v[0], on])
	print("[g646-bench] done"); get_tree().quit()
