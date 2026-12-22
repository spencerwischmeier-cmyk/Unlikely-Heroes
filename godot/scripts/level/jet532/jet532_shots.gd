extends SceneTree
## jet532 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/jet532/jet532_shots.gd -- --shots=<prefix> [--no-jet532]
## Writes <prefix>.png: the jets burning steady and in a dash, and the tow line near and at swing distance.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/j532"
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
	var dk := StandardMaterial3D.new(); dk.albedo_color = Color(0.16, 0.18, 0.24)
	var J = load("res://scripts/level/jet532/jet532.gd")
	var P = load("res://scripts/player.gd").new()
	var cm_: StandardMaterial3D = P._flame_mat(Color(0.85, 0.97, 1.0), 6.0); var om_: StandardMaterial3D = P._flame_mat(Color(0.25, 0.8, 1.0), 3.5); om_.albedo_color.a = 0.55
	P.free()
	var set_: Array = []
	for i in 2:
		var pv := Node3D.new(); w.add_child(pv); pv.position = Vector3(i * 0.5 - 0.25, 1.6, 0); set_.append(pv)
		var c := CylinderMesh.new(); c.top_radius = 0.05; c.bottom_radius = 0.0; c.height = 0.5; c.radial_segments = 12; c.rings = 1
		var o := CylinderMesh.new(); o.top_radius = 0.08; o.bottom_radius = 0.012; o.height = 0.75; o.radial_segments = 12; o.rings = 1
		J.flame(_mi(pv, c, cm_, Vector3(0, -0.25, 0)), _mi(pv, o, om_, Vector3(0, -0.37, 0)))
		var nz := CylinderMesh.new(); nz.top_radius = 0.06; nz.bottom_radius = 0.1; nz.height = 0.12; _mi(w, nz, dk, pv.position + Vector3(0, 0.05, 0))
		pv.scale = Vector3(1.2, 1.25, 1.2)
	var gm2 := StandardMaterial3D.new(); gm2.albedo_color = Color.BLACK; gm2.emission_enabled = true; gm2.emission = Color(1, 0.8, 0.35); gm2.emission_energy_multiplier = 3
	var rm := CylinderMesh.new(); rm.top_radius = 0.035; rm.bottom_radius = 0.035; rm.height = 1.0
	var rope := _mi(w, rm, gm2, Vector3(20, 3, 0)); J.line(rope); rope.rotation.z = -0.9; rope.scale = Vector3(1, 7, 1)
	await _skip(9); await _shot(Vector3(0, 1.2, 0), Vector3(0.1, 0.12, 1), 2.2); 
	for p in set_: p.rotation.x = 1.05; p.scale = Vector3(1.2, 1.3, 1.2)
	await _shot(Vector3(0, 1.3, 0.3), Vector3(0.5, 0.35, 1), 4.6)
	await _shot(Vector3(20, 3, 0), Vector3(0.1, 0.1, 1), 1.6); await _shot(Vector3(20, 3, 0), Vector3(0.1, 0.1, 1), 9.0)
	out.save_png(pre + ".png"); print("[jet532] saved ", pre, ".png")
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
