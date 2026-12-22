extends SceneTree
## lamp531 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/lamp531/lamp531_shots.gd -- --shots=<prefix> [--no-lamp531]
## Writes <prefix>.png: signal lights (the last one between blinks) near and far, and the depot's hanging lamp from below and above.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/l531"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 4, H, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var L531 = load("res://scripts/level/lamp531/lamp531.gd"); var M = load("res://scripts/mats.gd")
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.13, 0.14, 0.17); dark.metallic = 0.4; dark.roughness = 0.6
	var cols := [Color(1, 0.25, 0.2), Color(0.25, 1, 0.45), Color(1, 0.6, 0.15), Color(1, 0.3, 0.2)]
	for i in 4:
		var s := SphereMesh.new(); s.radius = 0.2; s.height = 0.4; s.radial_segments = 10; s.rings = 6
		var ball := _mi(w, s, M.glow(cols[i], 9.0 if i < 3 else 0.4), Vector3(i * 0.7 - 1.05, 0.26, 0))
		var c := CylinderMesh.new(); c.top_radius = 0.18; c.bottom_radius = 0.24; c.height = 0.16
		L531.signal_light(ball, 0.2, _mi(w, c, dark, ball.position - Vector3(0, 0.18, 0)))
	await _skip(9); await _shot(Vector3(0, 0.25, 0), Vector3(0.1, 0.35, 1), 4.2); await _shot(Vector3(0, 1.0, 0), Vector3(0.1, 0.12, 1), 16.0)
	var p := Vector3(0, 3, 0)
	var sh := CylinderMesh.new(); sh.top_radius = 0.15; sh.bottom_radius = 0.55; sh.height = 0.35
	var bu := SphereMesh.new(); bu.radius = 0.18; bu.height = 0.36
	L531.hanging(_mi(w, sh, dark, p + Vector3(0, 0.1, 0)), _mi(w, bu, M.glow(Color(1, 0.85, 0.6), 6.0), p - Vector3(0, 0.05, 0)))
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.82, 0.6); l.light_energy = 2.2; l.omni_range = 11.0; l.position = p; w.add_child(l)
	await _shot(p, Vector3(0.2, -0.5, 1), 2.4); await _shot(p, Vector3(0.2, 0.25, 1), 2.4)
	out.save_png(pre + ".png"); print("[lamp531] saved ", pre, ".png")
	quit()

func _mi(w: Node3D, m: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = at; w.add_child(mi); return mi

func _skip(k: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in k: await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame

func _shot(at: Vector3, from: Vector3, d: float, y := 0) -> void:
	cam.position = at + from.normalized() * d; cam.look_at(at); cam.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, y)); n += 1
