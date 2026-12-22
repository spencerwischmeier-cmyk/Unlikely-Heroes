extends Node
## i658 bench, no level: a garden channel, a round pond and the fountain's pool under the game's own sky, sun and grade, with the old
## hoops (0) and with the water's own rings and drops (1).
##   xvfb-run godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 res://tools/i658_bench.tscn -- <out prefix>
const X := preload("res://scripts/level/i658/i658.gd")
const P5 := preload("res://scripts/level/pond505/pond505.gd")
func _ready() -> void: _run.call_deferred()
func _put(w: Node3D, m: Mesh, p: Vector3, c: Color) -> MeshInstance3D:
	var b := MeshInstance3D.new(); b.mesh = m; b.position = p
	var mt := StandardMaterial3D.new(); mt.albedo_color = c; mt.roughness = 0.85; b.material_override = mt; w.add_child(b)
	return b
func _box(w: Node3D, s: Vector3, p: Vector3, c: Color) -> void:
	var bm := BoxMesh.new(); bm.size = s; _put(w, bm, p, c)
func _cyl(w: Node3D, r: float, h: float, p: Vector3, c: Color) -> void:
	var m := CylinderMesh.new(); m.top_radius = r; m.bottom_radius = r; m.height = h; _put(w, m, p, c)
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); add_child(w)
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	_box(w, Vector3(60, 0.2, 60), Vector3(0, -0.1, 0), Color(0.45, 0.42, 0.36))
	var stone := Color(0.55, 0.52, 0.45)
	# channel 1.4 wide, flowing along x
	for z: float in [0.8, -0.8]: _box(w, Vector3(9, 0.35, 0.2), Vector3(0, 0.175, z), stone)
	for i in 9: _box(w, Vector3(0.9, 0.1, 1.4), Vector3(-4 + i, 0.05, 0), stone.darkened(0.1 + 0.2 * (i % 2)))
	var sh := Shader.new(); sh.code = X.extend((load("res://shaders/water_hd.gdshader") as Shader).code)
	var wm := ShaderMaterial.new(); wm.shader = sh; wm.set_shader_parameter("flow", Vector2(0.6, 0))
	var pm := PlaneMesh.new(); pm.size = Vector2(9, 1.4)
	var ch := _put(w, pm, Vector3(0, 0.245, 0), stone); ch.material_override = wm; ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the fountain's pool
	var pool := MeshInstance3D.new(); pool.set_script(P5); w.add_child(pool); pool.position = Vector3(0, -0.6, -6)
	_cyl(w, 3.3, 0.2, Vector3(0, 0.13, -6), Color(0.1, 0.42, 0.42)); _cyl(w, 2.4, 1.0, Vector3(0, 0.3, -6), stone)
	_box(w, Vector3(0.3, 1.5, 0.3), Vector3(0.3, 0.85, 0), Color(0.75, 0.2, 0.15))       # someone standing in it
	var x: Node = X.new(); w.add_child(x); x.set_process(false)
	x._take(wm); x._take(pool.material_override)
	var hoops: Array = []
	var tm := TorusMesh.new(); tm.inner_radius = 0.9; tm.outer_radius = 1.0; tm.rings = 20; tm.ring_segments = 3
	var hm := StandardMaterial3D.new(); hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hm.albedo_color = Color(0.85, 0.97, 1.0, 0.35)
	var rings: Array[Vector4] = [Vector4(0.3, 0.1, 0.4, 1.1), Vector4(-1.6, -0.1, 0.55, 0.9), Vector4(2.4, 0.1, 0.2, 0.6), Vector4(0.2, -3.2, 0.4, 1.0), Vector4(-1.5, -3.6, 0.25, 0.7), Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	for r in rings:
		if r.w == 0.0: continue
		var h := _put(w, tm, Vector3(r.x, 0.27, r.y), stone); h.material_override = hm; hoops.append(h)
		var k := r.z / 0.7; var s := lerpf(0.15, 0.9 * r.w, 1.0 - (1.0 - k) * (1.0 - k)); h.scale = Vector3(s, 1, s)
	var cam := Camera3D.new(); cam.fov = 60; w.add_child(cam); cam.make_current()
	for on in 2:
		for h in hoops: h.visible = on == 0
		for v in [["channel", Vector3(-0.6, 2.0, 3.6), Vector3(0, 0.2, 0), 0.245], ["pool", Vector3(-0.6, 2.2, 0.9), Vector3(0, 0.2, -3.2), 0.28]]:
			cam.position = v[1]; cam.look_at(v[2])
			for m: ShaderMaterial in x.mats:
				m.set_shader_parameter("ring_y658", v[3])
				if on == 1: m.set_shader_parameter("rings658", rings)
			for i in 14: await get_tree().process_frame
			if on == 1:
				x.throw(Vector3(0.3, 0.25, 0.1) if v[0] == "channel" else Vector3(0.2, 0.28, -3.2), 1.3); x.throw(Vector3(-1.6, 0.25, -0.1) if v[0] == "channel" else Vector3(-1.5, 0.28, -3.6), 0.7)
				for i in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [out, v[0], on])
	print("[i658-bench] done"); get_tree().quit()
