extends SceneTree
## g644 stills (dev only): the four citizens on a bare floor under the game's own sky, sun and grade, before (top) and after (bottom).
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g644/g644_shots.gd -- --shots=<out.png> [--outfit=0..5] [--dist=1.5] [--turn=0.5] [--at=head|chest|legs|full] [--only=cit_frog] [--wear=0..2]
const C499 := preload("res://scripts/level/close499/close499.gd")
const W := 480
const H := 520
func _initialize() -> void: _run.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return d

func _run() -> void:
	var G = load("res://scripts/level/g644/g644.gd"); var CL = load("res://scripts/level/citlook495/citlook495.gd")
	var kinds: Array = C499.KINDS.filter(func(k): return _arg("only", k) == k)
	root.size = Vector2i(W, H)
	var out := Image.create(W * kinds.size(), H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(80, 1, 80); mi.mesh = bm; mi.position.y = -0.5; w.add_child(mi)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var dist := float(_arg("dist", "1.5")); var at := _arg("at", "head"); var turn := float(_arg("turn", "0.5"))
	for row in 2:
		G.ON = row == 1
		C499._keep.clear(); CL._mats.clear(); CL._meshes.clear()
		C499.ON = row == 0      # the joined normals go in once; the second row only adds the finish
		if row == 0: C499.warm()
		else: for k: String in C499.KINDS:
			var q: Node = load("res://models/citizens/%s.glb" % k).instantiate()
			for m: MeshInstance3D in q.find_children("*", "MeshInstance3D", true, false): if m.skin: G.finish(k, m.mesh.surface_get_material(0))
			set_meta(k, q)
		for i in kinds.size():
			var k: String = kinds[i]
			if row == 0: set_meta("keep" + k, load("res://models/citizens/%s.glb" % k))
			var h := Node3D.new(); w.add_child(h)
			var m: Node3D = load("res://models/citizens/%s.glb" % k).instantiate(); h.add_child(m)
			CL._dress(h, k, int(_arg("outfit", "0")), int(_arg("wear", "0")), 0x7f7f7f7f)
			var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false); ap.play("idle"); ap.seek(0.5, true); ap.pause()
			var top: float = {cit_frog = 1.35, cit_bird = 1.58, cit_mole = 1.08, cit_goat = 1.5}[k]
			var y: float = {head = top, chest = top * 0.62, legs = top * 0.25, full = top * 0.55}[at]
			var sun_side := Vector3(sin(turn), 0.12, cos(turn)).normalized()
			cam.position = Vector3(0, y, 0) + sun_side * dist; cam.look_at(Vector3(0, y, 0)); cam.reset_physics_interpolation()
			for f in 6: await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(W, H)
			out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(i * W, row * H))
			h.free()
	out.save_png(_arg("shots", "/tmp/g644.png")); print("[g644] saved")
	quit()
