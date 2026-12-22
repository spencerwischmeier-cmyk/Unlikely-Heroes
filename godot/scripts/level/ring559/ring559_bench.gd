extends Node
## ring559 bench, no level: the side-job pieces (`--no-ring559` = as they were) as the PC's own renderer draws them.
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 1600x900 res://tools/ring559_bench.tscn -- <out.png> --quality=pc --draw309-pc
const X := preload("res://scripts/level/ring559/ring559.gd")

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	var w := Node3D.new(); add_child(w)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.7, 0.76)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.68, 0.8); env.ambient_light_energy = 0.4; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 25, 0); sun.light_color = Color(1, 0.9, 0.78); sun.light_energy = 1.0; sun.shadow_enabled = true; w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.42, 0.38, 0.35); fl.material_override = fm; w.add_child(fl)
	var J: Node = load("res://scripts/systems/side_jobs.gd").new(); J._mats()       # its own builders and materials, outside a level
	var root := Node3D.new(); root.name = "SideJobs"; w.add_child(root); J.root = root
	var foot := MeshInstance3D.new(); foot.mesh = J._cylm(1.35, 1.45, 0.1, 24); foot.material_override = J.mats.dark; w.add_child(foot); foot.position = Vector3(-2.6, 0.05, 2.0)
	J._pad("sprint", Vector3(-2.6, 0, 2.0))
	for k in 2:
		var g := Node3D.new(); root.add_child(g); g.position = Vector3(-1.6 + k * 4.4, 2.2, -2.0); g.rotation.y = 0.3 - k * 0.7
		var tm := TorusMesh.new(); tm.inner_radius = 2.1 * 0.86; tm.outer_radius = 2.1; tm.rings = 32; tm.ring_segments = 8
		J._mesh(tm, J.mats.ring if k == 0 else J.mats.ring_dim, Vector3.ZERO, g).rotation.x = PI / 2
	var st := Node3D.new(); root.add_child(st); st.position = Vector3(0.7, 0, 3.2)
	J._mesh(J._cylm(1.0, 1.05, 0.12, 24), J.mats.hazard, Vector3(0, 0.06, 0), st); J._mesh(J._cylm(0.8, 0.8, 0.06, 24), J.mats.yellow, Vector3(0, 0.15, 0), st)
	J._mesh(J._cylm(0.95, 0.95, 0.02, 24), J.mats.pad, Vector3(0, 0.13, 0), st); J._mesh(J._boxm(Vector3(0.9, 0.02, 0.18)), J.mats.hazard, Vector3(0, 0.19, 0), st)
	var pm2 := PrismMesh.new(); pm2.size = Vector3(0.7, 0.8, 0.2); J._mesh(pm2, J.mats.ring, Vector3(0, 1.6, 0), st).rotation.z = PI
	var S: Node = load("res://scripts/systems/sky_zones.gd").new()                    # a lamp run as sky_zones lays it: along the floor, then up
	S._unit = BoxMesh.new(); S._unit.size = Vector3.ONE; S._cable_mat = StandardMaterial3D.new(); S._cable_mat.albedo_color = Color(0.12, 0.12, 0.13); S._cable_mat.roughness = 0.8
	var run := Node3D.new(); run.name = "SkyTurbineRun0"; w.add_child(run)
	S._box(run, Vector3(3.6, 0.04, 2.6), Vector3(0.09, 0.08, 2.75), Vector3.BACK); S._box(run, Vector3(3.6, 1.1, 1.185), Vector3(0.08, 2.2, 0.08), Vector3.BACK)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	var bulb := SphereMesh.new(); bulb.radius = 0.09; bulb.height = 0.18; bulb.radial_segments = 8; bulb.rings = 4; mm.mesh = bulb; mm.instance_count = 9
	for k in 9:
		mm.set_instance_transform(k, Transform3D(Basis(), Vector3(3.6, 0.08, 3.975 - k * 0.55) if k < 6 else Vector3(3.6, (k - 5) * 0.55, 1.225))); mm.set_instance_color(k, S.C_ON if k < 3 else S.C_CHARGE if k < 5 else S.C_OFF)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; var bm := StandardMaterial3D.new(); bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bm.vertex_color_use_as_albedo = true; mi.material_override = bm; run.add_child(mi)
	if X.on(): X.watch(w)
	var cam := Camera3D.new(); cam.fov = 48; w.add_child(cam); cam.position = Vector3(0.6, 2.7, 8.4); cam.look_at(Vector3(0.4, 1.3, 1.0)); cam.make_current()
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
