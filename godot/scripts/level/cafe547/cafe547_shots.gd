extends SceneTree
## cafe547 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/cafe547/cafe547_shots.gd -- --shots=<prefix> [--no-cafe547]
## Writes <prefix>.png: the cafe terrace, a table and chairs close, a parasol from below, a telescope.
## Stands in for the level: only what the tower's builder asks for.
class Stub extends Node3D:
	func mesh_at(m: Mesh, mat: Material, pos: Vector3, parent: Node = self) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = pos; parent.add_child(mi); return mi
	func box(pos: Vector3, size: Vector3, mat: Material, _c := true, parent: Node = self) -> MeshInstance3D:
		var bm := BoxMesh.new(); bm.size = size; return mesh_at(bm, mat, pos, parent)
	func block(x: float, z: float, sx: float, sz: float, h: float, y0 := 0.0, mat: Material = null, _l := true) -> MeshInstance3D: return box(Vector3(x, y0 + h / 2, z), Vector3(sx, h, sz), mat)
	func railing(_a, _b, _c, _d, _e := 0.0) -> void: pass
	func rail(_p) -> void: pass
	func hint_sign(_t, _p, _y := 0.0) -> void: pass
	func prop(_n, _p, _y := 0.0, _s := 1.0, _c := true) -> Node3D: return Node3D.new()

const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/h547"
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
	var P = load("res://scripts/level/areas/plaza.gd"); var st := Stub.new(); w.add_child(st)
	P.L = st; P._made = []; P.life = P.LIFE.new(); st.add_child(P.life); P.life.set_process(false); P._cafe()
	var tel: Node3D = P.frame(Vector3(9.6, 0, 43.2), PI * 0.8)     # as in _props
	P.cy(Vector3(0, 0.6, 0), 0.08, 0.16, 1.2, "dark", 8, tel); P.cy(Vector3(0, 1.3, 0.2), 0.12, 0.16, 1.0, "brass", 12, tel).rotation.x = 1.2
	load("res://scripts/level/cafe547/cafe547.gd").dress(P._made); P._merge_static()
	await _skip(9); await _shot(Vector3(-12.2, 1.1, 23.6), Vector3(0.7, 0.18, 1), 8.0)
	await _shot(Vector3(-10.6, 0.7, 25.0), Vector3(1, 0.45, 0.6), 3.2)
	await _shot(Vector3(-10.6, 2.0, 25.0), Vector3(1, -0.35, 0.3), 3.6)
	await _shot(Vector3(9.6, 0.95, 43.2), Vector3(1, 0.2, 0.55), 2.9)
	out.save_png(pre + ".png"); print("[cafe547] saved ", pre, ".png")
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
