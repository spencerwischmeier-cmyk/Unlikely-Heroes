extends SceneTree
## pen551 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/pen551/pen551_shots.gd -- --shots=<prefix> [--no-pen551]
## Writes <prefix>.png: a cage, the arena trolley and hook, the watch tower, the ladle; row two: the hanging container, the trolley from above.
## Stands in for the level: only what the yard's builders ask for.
class Stub extends Node3D:
	func mesh_at(m: Mesh, mat: Material, pos: Vector3, parent: Node = self) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = pos; parent.add_child(mi); return mi
	func box(pos: Vector3, size: Vector3, mat: Material, _c := true, parent: Node = self) -> MeshInstance3D:
		var bm := BoxMesh.new(); bm.size = size; return mesh_at(bm, mat, pos, parent)
	func block(x: float, z: float, sx: float, sz: float, h: float, y0 := 0.0, mat: Material = null, _l := true) -> MeshInstance3D: return box(Vector3(x, y0 + h / 2, z), Vector3(sx, h, sz), mat)
	func railing(_a, _b, _c, _d, _e := 0.0) -> void: pass
	func rail(_p) -> void: pass
	var gates := {}; var mat_rust: Material = null
	func rect(cx: float, cz: float, a: float, d: float) -> Rect2: return Rect2(cx - a * 0.5, cz - d * 0.5, a, d)
	func island(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null) -> void: pass
	var crate_spots: Array = []; var checkpoints: Array = []; var rails: Array = []
	func label(_a, _b, _c = 0.0, _d = null, _e = 0.0) -> void: pass
	func hint_sign(_t, _p, _y := 0.0) -> void: pass
	func prop(_n, _p, _y := 0.0, _s := 1.0, _c := true) -> Node3D: return Node3D.new()

const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c551"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 4, H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var Y = load("res://scripts/level/areas/yard.gd"); var st := Stub.new(); w.add_child(st); var life: Node3D = load("res://scripts/level/yard/yard_life.gd").new()
	Y._cage(st, Vector3(80, 0, 0), 0.0); Y._pen(st, life); Y._arena(st, life); Y._foundry(st, life); Y._row(st, life)
	await _skip(9); await _shot(Vector3(80, 1.6, 0.6), Vector3(-0.5, 0.35, 1), 6.2)
	await _shot(Vector3(0, 12.4, -97), Vector3(0.6, -0.12, 1), 11.0)
	await _shot(Vector3(30.6, 6.3, -75), Vector3(1, -0.1, 0.35), 6.5)
	await _shot(Vector3(15, 11.2, -126), Vector3(0.35, 0.35, 1), 9.5)
	n = 0; await _shot(Vector3(-44, 4.4, -80), Vector3(0.75, 0.25, 0.8), 8.5, H)
	await _shot(Vector3(-44, 12.2, -80), Vector3(0.5, 0.35, 1), 7.0, H)
	out.save_png(pre + ".png"); print("[pen551] saved ", pre, ".png")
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
