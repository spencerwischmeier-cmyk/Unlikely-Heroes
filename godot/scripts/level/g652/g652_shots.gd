extends SceneTree
## g652 stills (dev only): people at work on a bare floor under the game's own sky, sun and grade, before (top) and after (bottom):
## a sweeper going each way, the angler, a bun seller at rest, and somebody turning round where they stand.
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g652/g652_shots.gd -- --shots=<out.png> [--turn=0.9] [--dist=3.2]
const W := 420
const H := 480
func _initialize() -> void: _run.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return d

func _run() -> void:
	var G = load("res://scripts/level/g652/g652.gd"); var C = load("res://scripts/level/citlook496/citlook496.gd")
	load("res://scripts/level/close499/close499.gd").warm()
	root.size = Vector2i(W, H)
	var jobs := [["_b_sweep", {sp = "frog"}, 2.0], ["_b_sweep", {sp = "mole"}, 9.5], ["_b_sweep", {sp = "bird"}, 3.0], ["_b_fisher", {sp = "goat"}, 2.0], ["_b_vendor", {sp = "mole"}, 1.6]]
	var out := Image.create(W * jobs.size(), H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(80, 1, 80); mi.mesh = bm; mi.position.y = -0.5; w.add_child(mi)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var dist := float(_arg("dist", "3.0")); var turn := float(_arg("turn", "0.9"))
	for row in 2:
		G.ON = row == 1; C._libs.clear()
		for i in jobs.size():
			var j: Array = jobs[i]
			var L: Node = load("res://scripts/level/life/life.gd").new()
			var g := {root = Node3D.new(), p = {}, d = j[1]}; w.add_child(g.root)
			L.call(j[0], g, j[1])
			var who: Dictionary = g.p.who if g.p.has("who") else g.p.v
			if j[0] == "_b_vendor" and row == 1: who.node.position.z -= 0.2      # as vend227.gd stands him
			RenderingServer.render_loop_enabled = false
			for f in int(float(j[2]) * 60.0):
				L.t += 1.0 / 60.0
				if j[0] == "_b_sweep": L._t_sweep(g.p, 1.0 / 60.0)
				elif j[0] == "_b_fisher": g.p.next = 99.0; L._t_fisher(g.p, 1.0 / 60.0)
				await process_frame
			RenderingServer.render_loop_enabled = true
			var at: Vector3 = who.node.global_position + Vector3(0, 0.72, 0)
			var yaw: float = who.node.global_rotation.y + turn
			cam.position = at + Vector3(sin(yaw), 0.18, cos(yaw)).normalized() * dist; cam.look_at(at); cam.reset_physics_interpolation()
			for f in 3: await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
			out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(i * W, row * H))
			g.root.free(); L.free(); print("[g652] shot ", row, " ", i)
	out.save_png(_arg("shots", "/tmp/g652.png")); print("[g652] saved")
	quit()
