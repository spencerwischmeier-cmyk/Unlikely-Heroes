extends SceneTree
## g754 stills (dev only): citizens at talking distance on a bare floor under the game's own sky, sun and grade.
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g754/g754_shots.gd -- --shots=<out.png>
##     [--who=frog:0:1,goat:3:2 (kind:outfit:wear) | --seed=754 --n=10] [--views=face,side,chest,back,handl,handr,feet] [--size=400] [--g754-off]
const C499 := preload("res://scripts/level/close499/close499.gd")
const KINDS := ["frog", "bird", "mole", "goat"]
func _initialize() -> void: _run.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return d

func _run() -> void:
	var CL = load("res://scripts/level/citlook495/citlook495.gd")
	var who: Array = []
	if _arg("who", "") != "": who = Array(_arg("who", "").split(",")).map(func(s): return [s.get_slice(":", 0), int(s.get_slice(":", 1)), int(s.get_slice(":", 2))])
	else:
		var rng := RandomNumberGenerator.new(); rng.seed = int(_arg("seed", "754"))
		for i in int(_arg("n", "10")): who.append([KINDS[rng.randi() % 4], rng.randi() % 6, rng.randi() % 3])
	var views := _arg("views", "face,side,chest,back").split(","); var S := int(_arg("size", "400"))
	root.size = Vector2i(S, S)
	var out := Image.create(S * views.size(), S * who.size(), false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(80, 1, 80); mi.mesh = bm; mi.position.y = -0.5; w.add_child(mi)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	C499.warm()
	for i in who.size():
		var k: String = "cit_" + who[i][0]
		var h := Node3D.new(); w.add_child(h)
		var m: Node3D = load("res://models/citizens/%s.glb" % k).instantiate(); h.add_child(m)
		CL._dress(h, k, who[i][1], who[i][2], 0x7f7f7f7f)
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false); ap.play("idle"); ap.seek(0.5, true); ap.pause()
		var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
		print("[g754] %d %s outfit %d wear %d" % [i, k, who[i][1], who[i][2]])
		for f in 2: await process_frame
		var at := func(b: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin
		var head: Vector3 = at.call("Head") + Vector3(0, 0.16, 0.05)
		for v in views.size():
			var p := head; var d := Vector3(0.25, 0.08, 1); var r := 1.15
			match views[v]:
				"side": d = Vector3(1, 0.1, 0.35)
				"side2": d = Vector3(-1, 0.1, 0.35)
				"chest": p = Vector3(0, head.y * 0.6, 0); d = Vector3(0.35, 0.12, 1); r = 1.3
				"back": p = Vector3(0, head.y * 0.75, 0); d = Vector3(-0.5, 0.2, -1); r = 1.6
				"handl": p = at.call("LeftHand"); d = Vector3(1, 0.1, 0.7); r = 0.6
				"handr": p = at.call("RightHand"); d = Vector3(-1, 0.1, 0.7); r = 0.6
				"feet": p = Vector3(0, 0.15, 0); d = Vector3(0.5, 0.35, 1); r = 1.0
				"eye": d = Vector3(0.15, 0.02, 1); r = 0.62
			cam.position = p + d.normalized() * r; cam.look_at(p)
			for f in 5: await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(S, S)
			out.blit_rect(im, Rect2i(0, 0, S, S), Vector2i(v * S, i * S))
		h.free()
	out.save_png(_arg("shots", "/tmp/g754.png")); print("[g754] saved")
	quit()
