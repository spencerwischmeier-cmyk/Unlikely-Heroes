extends SceneTree
## bank548 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/bank548/bank548_shots.gd -- --shots=<prefix> [--no-bank548]
## Writes <prefix>.png: the screen console near and from the side, a wind baffle, the lift's pulley.
## Stands in for the level: only what the mast's builders ask for.
class Stub extends Node3D:
	func mesh_at(m: Mesh, mat: Material, pos: Vector3, parent: Node = self) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = pos; parent.add_child(mi); return mi
	func box(pos: Vector3, size: Vector3, mat: Material, _c := true, parent: Node = self) -> MeshInstance3D:
		var bm := BoxMesh.new(); bm.size = size; return mesh_at(bm, mat, pos, parent)
	func block(x: float, z: float, sx: float, sz: float, h: float, y0 := 0.0, mat: Material = null, _l := true) -> MeshInstance3D: return box(Vector3(x, y0 + h / 2, z), Vector3(sx, h, sz), mat)
	func railing(_a, _b, _c, _d, _e := 0.0) -> void: pass
	func rail(_p) -> void: pass
	var islands := {}; var heights := {}; var checkpoints: Array = []; var crate_spots: Array = []; var rails: Array = []; var dish_pivot: Node3D = null
	func lamp(_a, _b, _c = null, _d = 0.0) -> void: pass
	func label(_a, _b, _c = 0.0, _d = null, _e = 0.0) -> void: pass
	func hook(_a) -> void: pass
	func moving_platform(_a, _b, _c = 0.0, _d = null, _e = "") -> void: pass
	func hint_sign(_t, _p, _y := 0.0) -> void: pass
	func prop(_n, _p, _y := 0.0, _s := 1.0, _c := true) -> Node3D: return Node3D.new()

const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c548"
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
	var P = load("res://scripts/level/mast/mast_build.gd"); var st := Stub.new(); w.add_child(st); var fx: Node3D = load("res://scripts/level/mast/mast_fx.gd").new()
	P._make_mats(); P._gallery(st, fx); P._east_route(st, fx); P._pylon(st, fx); P.flush(st)
	for l: Label3D in fx.screen_labels: l.text = "FREQ 118.42\nGAIN 24%"
	await _skip(9); await _shot(Vector3(7.0, 9.2, -31.0), Vector3(1, 0.55, 0.35), 3.4)
	await _shot(Vector3(7.2, 9.0, -30.2), Vector3(1, 0.5, 1.3), 2.0)
	await _shot(Vector3(27.9, P.C1_Y + 1.2, P.C1.position.y + 0.1), Vector3(0.45, 0.12, 1), 4.4)
	await _shot(Vector3(P.LIFT.x, P.P2_Y + 3.1, P.LIFT.z), Vector3(0.7, -0.35, 1), 4.6)
	out.save_png(pre + ".png"); print("[bank548] saved ", pre, ".png")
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
