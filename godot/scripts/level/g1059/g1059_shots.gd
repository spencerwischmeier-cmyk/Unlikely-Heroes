extends SceneTree
## g1059 stills (dev only): the leaving shuttle at three moments, from the plaza and from the docks, on Forward+ under the real sky.
##   xvfb-run -a godot --path godot --rendering-method forward_plus --resolution 1920x1080 -s res://scripts/level/g1059/g1059_shots.gd -- --quality=pc [--no-g1059] <out.png>
class Tr extends Node3D:
	const P507 := preload("res://scripts/level/puff507/puff507.gd")
	var t := 0.0; var mm: MultiMesh; var nx := 0; var births := []
	func _ready() -> void:
		var q := QuadMesh.new(); mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = q; mm.instance_count = 1400
		var sm := ShaderMaterial.new(); var sh := Shader.new(); sh.code = P507.SHADER; sm.shader = sh
		var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = sm; i.custom_aabb = AABB(Vector3(-900, -900, -900), Vector3(1800, 1800, 1800)); add_child(i); set_meta("m", sm)
		for k in 1400: mm.set_instance_transform(k, P507.row(Vector3(0, -3000, 0), Vector3.ZERO, 0.0, 0.001, -1.0))
	func _puff(p: Vector3, v: Vector3, c: Color, s: float, l: float) -> void:
		mm.set_instance_transform(nx, P507.row(p, v, s, l, t)); mm.set_instance_color(nx, c); nx = (nx + 1) % 1400; births.append(t + l)
class Lv extends Node3D:
	var mat_brass: Material
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var out := OS.get_cmdline_user_args()[-1]
	for k in ["wind_gust", "sky429_t"]: RenderingServer.global_shader_parameter_add(k, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add("w651", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 1e4, 0))
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new(); mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 60; cam.far = 4000; cam.make_current()
	var lv := Lv.new(); lv.mat_brass = load("res://scripts/mats.gd").brass(); w.add_child(lv)
	var ev: Node3D = load("res://scripts/level/panic/evac.gd").new(); ev.L = lv; w.add_child(ev); ev.set_process(false)
	var tr := Tr.new(); w.add_child(tr); ev.traffic = tr
	ev.ship.visible = true; ev.ship.position = ev.DOCK; ev.state = "leave"; ev.t = 9.0; ev.p_from = ev.DOCK; ev.p_to = ev.DOCK + Vector3(60, 260, 320)
	var im := Image.create(1920 * 3, 1080 * 2, false, Image.FORMAT_RGB8); var n := 0; var top := 0
	for f in int(11.0 / (1.0 / 60.0)):
		tr.t += 1.0 / 60.0
		if ev.state == "leave": ev._process(1.0 / 60.0)
		tr.births = tr.births.filter(func(b): return b > tr.t); top = maxi(top, tr.births.size())
		if f in [300, 430, 535]:
			tr.get_meta("m").set_shader_parameter("now", tr.t)
			for k in 2:
				cam.position = Vector3(0, 9, 35) if k == 0 else Vector3(40, 3, 20); cam.look_at((ev.DOCK as Vector3).lerp(ev.ship.position, 0.55) if ev.ship.visible else Vector3(60, 100, 150))
				for i in 2: await process_frame
				await RenderingServer.frame_post_draw
				var g := root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(1920, 1080); im.blit_rect(g, Rect2i(0, 0, 1920, 1080), Vector2i(n * 1920, k * 1080))
			n += 1
	im.save_png(out); print("[evac] most puffs alive ", top); quit()
