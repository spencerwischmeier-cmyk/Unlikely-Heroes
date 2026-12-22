extends Node
## g638 bench, no level: the changed pieces as the PC's own renderer (Forward+) draws them.
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 1280x720 res://tools/g638_bench.tscn -- <out.png> --quality=pc [--no-g638] [--g638-steel]
## --g638-steel: the untextured pieces that got img496's close-up layer instead (container door, cargo, grind rail, gate post, stall wreck)
const A496 := preload("res://scripts/level/air496/air496.gd")
const R496 := preload("res://scripts/level/react496/react496.gd")
const RL := preload("res://scripts/level/routes/routes_look.gd")

func _ready() -> void: _run.call_deferred()

func _mi(w: Node, m: Mesh, at: Vector3, k := 1.0, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.position = at; mi.scale = Vector3.ONE * k; mi.rotation.y = yaw; w.add_child(mi); return mi

func _run() -> void:
	var w := Node3D.new(); add_child(w)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.7, 0.76)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.68, 0.8); env.ambient_light_energy = 0.4; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 25, 0); sun.light_color = Color(1, 0.9, 0.78); sun.shadow_enabled = true; w.add_child(sun)
	var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.42, 0.38, 0.35); _mi(w, pm, Vector3.ZERO).material_override = fm
	if OS.get_cmdline_user_args().has("--g638-steel"): await _steel(w)
	else: _soft(w)
	var cam := Camera3D.new(); cam.fov = 48; w.add_child(cam); cam.position = Vector3(0.0, 2.4, 7.4); cam.look_at(Vector3(0.0, 1.5, 0.0)); cam.make_current()
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()

func _soft(w: Node3D) -> void:
	_mi(w, RL.kit("res://models/routes/rt_flowers_a.glb").mesh, Vector3(-2.2, 0, 1.6), 1.0, PI)
	_mi(w, RL.kit("res://models/routes/rt_garden_lamp.glb").mesh, Vector3(-3.6, 0, 0.6))
	_mi(w, RL.kit("res://models/kit/planter.glb").mesh, Vector3(0.0, 0, 1.6), 0.8)
	_mi(w, RL.kit("res://models/mastkit/ms_office.glb").mesh, Vector3(5.5, 0, -7), 1.0)
	for k in 2:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = A496._sheet(0.4, 0.26, k == 0); mm.instance_count = 4
		for i in 4: mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(1.6 + i * 0.5, 0.15 + k * 0.45, 2.2 - k * 0.3))); mm.set_instance_color(i, (A496.LEAF if k == 0 else A496.PAPER)[i])
		var g := MultiMeshInstance3D.new(); g.multimesh = mm; w.add_child(g)
	_mi(w, A496._gull_mesh(), Vector3(0.4, 2.7, 1.5), 1.2, 0.8)
	var r = R496.new(); w.add_child(r); r.set_process(false); r.set_physics_process(false)
	if r.beads == null: r._make_beads()
	r.beads.position = Vector3(-1.6, 0.0, -2.4); r.beads.rotation.y = PI / 2; r.beads.visible = true

func _steel(w: Node3D) -> void:
	var R5 := preload("res://scripts/level/row555/row555.gd"); var P5 := preload("res://scripts/level/pick505/pick505.gd"); var L5 := preload("res://scripts/level/rail507/rail507.gd")
	var M := preload("res://scripts/mats.gd")
	var h := Node3D.new(); w.add_child(h)
	var at := Vector3(0, 0, 3.6)
	var a := _mi(h, R5._keep("leaf", R5._leaf), at + Vector3(-2.2, 1.2, 0)); a.name = "L52_leaf_a"; a.material_override = M.std(Color(0.18, 0.42, 0.45), 0.15, 0.74)
	a = _mi(h, R5._keep("crate", R5._crate), at + Vector3(-1.0, 0.45, 0.1)); a.name = "L52_cargo_a"; a.material_override = M.std(Color(0.52, 0.36, 0.2), 0.0, 0.85)
	var path := Path3D.new(); h.add_child(path); var c := Curve3D.new(); c.add_point(at + Vector3(-1.4, 1.75, 0.3)); c.add_point(at + Vector3(2.6, 1.75, 0.3))
	L5._row(path, L5._kit("coupling", L5._coupling), L5._mat("steel"), [L5._frame(c, 0.9, 4.0), L5._frame(c, 1.7, 4.0)], "Rail507Joints")
	P5.post(self, h, at + Vector3(2.4, 0, -0.4), 2.4)
	var CH := preload("res://scripts/level/layout/chaos.gd")
	a = _mi(h, CH.mesh_of("stall_wreck"), at + Vector3(0.7, 0, 0.2), 0.8, 0.5); a.name = "Chaos_stall_wreck"
	var i := Node.new(); i.name = "Img496"; i.set_script(preload("res://scripts/level/img496/img496.gd")); h.add_child(i)
	var t0 := Time.get_ticks_msec()
	while i.is_processing() and Time.get_ticks_msec() - t0 < 60000: await get_tree().process_frame
	print("[g638] crisp ", i.stats)

func mesh_at(m: Mesh, mat: Material, p: Vector3, to: Node) -> MeshInstance3D:       # (pick505 asks the level for this)
	var mi := _mi(to, m, p); mi.material_override = mat; return mi
