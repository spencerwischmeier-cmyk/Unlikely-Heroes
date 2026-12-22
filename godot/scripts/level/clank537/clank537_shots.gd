extends SceneTree
## clank537 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/clank537/clank537_shots.gd -- --shots=<prefix> [--no-clank537]
## Writes <prefix>.png: the LUCKY CLANK machine, a porch lantern, the burning drum and a windsock.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/v537"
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
	var C = load("res://scripts/level/clank537/clank537.gd"); var M = load("res://scripts/mats.gd"); var JK = load("res://scripts/level/junkyard/junk_kit.gd")
	var ck = load("res://scripts/level/junkyard/junk_opening.gd").Clank.new(); w.add_child(ck)
	var L := Node3D.new(); w.add_child(L); L.position = Vector3(2.6 + 20, -1.2, -90.8)
	var life = load("res://scripts/level/junkyard/junk_life.gd").new(); load("res://scripts/level/junkyard/env42.gd")._lantern(L, { pulse_mats = [] }, life); life.free()
	var d := CylinderMesh.new(); d.top_radius = 0.42; d.bottom_radius = 0.38; d.height = 0.95; d.radial_segments = 12; d.rings = 1
	C.drum(_mi(w, d, JK.mat("rust_obj"), Vector3(30, 0.47, 0)))
	for y in [0.2, 0.75]:
		var bn := CylinderMesh.new(); bn.top_radius = 0.43; bn.bottom_radius = 0.43; bn.height = 0.06; bn.radial_segments = 12; bn.rings = 1
		C.hoop(_mi(w, bn, JK.mat("dark"), Vector3(30, y, 0)))
	var B = load("res://scripts/level/mast/mast_build.gd"); B.mats = { white = M.std(Color(0.9, 0.9, 0.88), 0.1, 0.6), steel = M.std(Color(0.3, 0.32, 0.36), 0.7, 0.4) }
	B.windsock(w, load("res://scripts/level/mast/mast_fx.gd").new(), Vector3(40, 0, 0), 2.4, Vector3.RIGHT)
	await _skip(9); await _shot(Vector3(0, 0.95, 0), Vector3(0.45, 0.2, 1), 3.2); await _shot(Vector3(20, 1.1, 0), Vector3(0.4, 0.0, 1), 1.9)
	await _shot(Vector3(30, 0.5, 0), Vector3(0.3, 0.75, 1), 2.1); await _shot(Vector3(40, 2.4, 0.9), Vector3(1, 0.15, -0.8), 3.4)
	out.save_png(pre + ".png"); print("[clank537] saved ", pre, ".png")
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
