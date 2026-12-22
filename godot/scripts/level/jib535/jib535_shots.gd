extends SceneTree
## jib535 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/jib535/jib535_shots.gd -- --shots=<prefix> [--no-jib535]
## Writes <prefix>.png: the magnet crane, its cab, the magnet with the wreck, a floating rock and a gull.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/y535"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 5, H, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var A = load("res://scripts/level/areas/junkyard.gd"); var JK = load("res://scripts/level/junkyard/junk_kit.gd"); var M = load("res://scripts/mats.gd")
	var L := Lv.new(); w.add_child(L)
	L.glow_warm = M.glow(Color(1.0, 0.7, 0.35), 3.0); L.glow_cyan = M.glow(Color(0.3, 0.9, 1.0), 3.0); L.mat_dark = M.std(Color(0.16, 0.18, 0.22), 0.6, 0.5)
	var B = JK.Batch.new(); var rng := RandomNumberGenerator.new(); rng.seed = 7
	var life = load("res://scripts/level/junkyard/junk_life.gd").new()
	A._crane(L, B, life, Vector3.ZERO); A._vista(L, B, rng, life); B.flush(L, JK); life.free()
	await _skip(9)
	await _shot(Vector3(0, 8.6, -4.0), Vector3(1.0, -0.25, 0.35), 15.0)
	await _shot(Vector3(0.6, 11.0, 0.6), Vector3(0.9, 0.05, -0.9), 6.0)
	await _shot(Vector3(0, 6.3, -6.4), Vector3(1.0, 0.1, -0.7), 5.6)
	await _shot(Vector3(26, 0, 146), Vector3(0.2, 0.05, -1), 15.0)
	await _shot(Vector3(-25, 15, 86), Vector3(0.7, 0.5, 1), 3.4)
	out.save_png(pre + ".png"); print("[jib535] saved ", pre, ".png")
	quit()

class Lv extends Node3D:
	var glow_warm: Material
	var glow_cyan: Material
	var mat_dark: Material
	func box(pos: Vector3, size: Vector3, mat: Material, _c := true, parent: Node = self) -> MeshInstance3D:
		var m := BoxMesh.new(); m.size = size; return _put(m, mat, pos, parent)
	func cyl(pos: Vector3, rt: float, rb: float, h: float, mat: Material, sides := 24, _c := false) -> MeshInstance3D:
		var m := CylinderMesh.new(); m.top_radius = rt; m.bottom_radius = rb; m.height = h; m.radial_segments = sides; return _put(m, mat, pos, self)
	func _put(m: Mesh, mat: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = pos; parent.add_child(mi); return mi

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
