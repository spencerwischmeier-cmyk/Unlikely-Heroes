extends Node
## g647 bench, no level: every scrap piece up close, before and after, under the game's own sky, sun and grade.
##   xvfb-run godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x640 res://tools/g647_bench.tscn -- <out prefix> [--no-g647]
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); add_child(w)
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.roughness = 0.9; fm.albedo_color = Color(0.34, 0.28, 0.24); fl.material_override = fm; w.add_child(fl)
	var i := 0
	var cols := [JK.TEAL, JK.ORANGE, JK.CREAM, JK.RED, JK.GUN, JK.YELLOW, JK.RUST, JK.GUN]
	for kind in ["plate", "beam", "block", "pipe", "drum", "gear", "nut", "tire"]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = JK.mesh(kind); mm.instance_count = 1
		var b := Basis.from_euler(Vector3({plate = 0.9, gear = 1.1, tire = 1.1}.get(kind, 0.0), 0.5, {pipe = 1.57}.get(kind, 0.0)))
		if kind == "pipe": b = b.scaled_local(Vector3(0.5, 1, 0.5))
		var p := Vector3((i % 4) * 1.5 - 2.25, 0.55 if i < 4 else 0.5, -1.6 if i < 4 else 0.3)
		mm.set_instance_transform(0, Transform3D(b.scaled_local(Vector3.ONE * (0.9 if kind != "nut" else 0.7)), p)); mm.set_instance_color(0, cols[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; w.add_child(mi)
		if kind != "tire": mi.material_override = JK.mat("scrap")
		i += 1
	var H := load("res://scripts/level/heap518/heap518.gd")
	var x := 6.0
	for k in ["scrap_heap", "junk_pile"]:
		var n: Node3D = load("res://models/kit/%s.glb" % k).instantiate(); w.add_child(n); n.position = Vector3(x, 0, -0.6); H.dress(k, n); x += 4.6
	var cam := Camera3D.new(); cam.fov = 45; w.add_child(cam); cam.make_current()
	for v in [["row", Vector3(0, 2.0, 4.4), Vector3(0, 0.35, -0.6)], ["near", Vector3(-1.4, 1.1, 1.6), Vector3(-1.5, 0.45, -1.0)], ["heap", Vector3(7.6, 1.8, 4.6), Vector3(7.8, 0.7, -0.6)], ["far", Vector3(4, 3.0, 17), Vector3(4, 0.5, -0.6)]]:
		cam.position = v[1]; cam.look_at(v[2])
		for k in 12: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, v[0]])
	print("[g647-bench] done"); get_tree().quit()
