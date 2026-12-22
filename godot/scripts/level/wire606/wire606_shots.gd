extends SceneTree
## wire606 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/wire606/wire606_shots.gd -- --shots=<prefix> [--no-wire606]
## Writes <prefix>.png: cable pipe, its end, drainpipe, its foot; kerbs (striped, plain), wall lamp, rail plate, all from far.
const W := 480
const H_ := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c556"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H_)
	out = Image.create(W * 4, H_ * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var h := Node3D.new(); h.rotation.y = PI; w.add_child(h)      # turned to the sun
	var wall := _mi(h, BoxMesh.new(), StandardMaterial3D.new(), Vector3(0, 2.5, -0.25)); wall.scale = Vector3(30, 5, 0.5)
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.72, 0.68, 0.6); wall.material_override = wm
	var l = load("res://scripts/level/look64/look64.gd")
	l._cat = "docks"; l._rng.seed = 6464
	l._conduit(_at(-4.5), 3.6)
	l._pipe(_at(-1.5), 4.4)
	var got := [false, false]      # one striped kerb, one plain (the colour is drawn by chance)
	for i in 40:
		var before: int = l._n
		var was = l._rng.state
		var c: bool = l._rng.randf() < 0.35; l._rng.state = was
		if got[int(c)]: l._rng.randf(); continue
		got[int(c)] = true; l._kerb(_at(1.0 + 1.8 * int(c))); assert(l._n > before)
	l._wall_lamp(_at(2.0))
	l._vent(_at(4.6))
	l._rail_dressing(_at(6.2))
	l._flush(h)
	await _skip(9)
	await _shot(Vector3(-4.0, 2.3, 0.05), Vector3(0.35, 0.05, 1), 4.6)
	await _shot(Vector3(-4.6, 1.75, 0.05), Vector3(0.7, 0.2, 1), 1.5)
	await _shot(Vector3(-1.5, 2.2, 0.1), Vector3(-0.5, 0.05, 1), 6.2)
	await _shot(Vector3(-1.5, 0.35, 0.2), Vector3(-0.8, 0.4, 1), 1.6)
	n = 0
	await _shot(Vector3(1.9, 0.1, 0.1), Vector3(0.2, 0.5, 1), 3.6, H_)
	await _shot(Vector3(2.0, 2.4, 0.2), Vector3(0.6, -0.05, 1), 1.6, H_)
	await _shot(Vector3(6.2, 0.6, 0.1), Vector3(0.4, 0.2, 1), 1.6, H_)
	await _shot(Vector3(0.0, 1.8, 0), Vector3(0.3, 0.1, 1), 15.0, H_)
	out.save_png(pre + ".png"); print("[wire606] saved ", pre, ".png")
	quit()

func _at(x: float) -> Transform3D: return Transform3D(Basis(), Vector3(x, 0, 0))

func _mi(w: Node3D, m: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = at; w.add_child(mi); return mi

func _skip(k: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in k: await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame

func _shot(at: Vector3, from: Vector3, d: float, y := 0) -> void:
	at = at * Vector3(-1, 1, -1); cam.position = at + from.normalized() * Vector3(-1, 1, -1) * d; cam.look_at(at); cam.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i(0, 0, W, H_), Vector2i(n * W, y)); n += 1
