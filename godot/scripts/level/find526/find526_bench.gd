extends Node
## find526 bench, no level: the props after (find526 on) as the PC's own renderer draws them.
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 1600x900 res://tools/find526_bench.tscn -- <out.png> --quality=pc --draw309-pc
const X := preload("res://scripts/level/find526/find526.gd")

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	var w := Node3D.new(); add_child(w)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.7, 0.76)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.68, 0.8); env.ambient_light_energy = 0.4; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 25, 0); sun.light_color = Color(1, 0.9, 0.78); sun.light_energy = 1.0; sun.shadow_enabled = true; w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.42, 0.38, 0.35); fl.material_override = fm; w.add_child(fl)
	var t: Node3D = load("res://scripts/level/terrace/terrace_polish.gd").new(); t.name = "TerracePolish"; t.lines = false
	t.steamer_at = Vector3(-3.6, 0, 0); t.sack_at = Vector3(-1.3, 0, 0); t.topiary_at = Vector3(1.4, 0, 0); t.topiary_yaw = -0.3; t.feeder_at = Vector3(3.6, 0, 0.3); t.pond_at = Vector3(3.6, 0, 5)
	w.add_child(t); t.set_process(false)
	var p: Node3D = load("res://scripts/level/plaza/plaza_polish.gd").new(); p.name = "PlazaPolish"; p.fight = false
	p.busker_at = Vector3(-3.4, 0, 2.6); p.busker_yaw = 0.3; p.tin_at = Vector3(-1.4, 0, 2.6); p.scale_at = Vector3(0.6, 0, 2.9)
	w.add_child(p); p.set_process(false)
	var c: Node3D = load("res://scripts/level/junkyard/junk_opening.gd").Clank.new(); var j := Node3D.new(); j.name = "JunkOpening"; w.add_child(j); c.position = Vector3(2.8, 0, 2.6); j.add_child(c)
	if X.on(): X.dress(w)
	for n in t.get_children(): if "lid_flying" in n: n.lid.position += Vector3(0.75, -0.9, 0.7); n.lid.rotation.x = 0.0        # the lid beside it, to see inside
	var cam := Camera3D.new(); cam.fov = 48; w.add_child(cam); cam.position = Vector3(0.1, 3.4, 8.2); cam.look_at(Vector3(0.1, 0.7, 1.0)); cam.make_current()
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
