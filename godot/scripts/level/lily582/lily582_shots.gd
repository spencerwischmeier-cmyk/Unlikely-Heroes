extends SceneTree
## lily582 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/lily582/lily582_shots.gd -- --shots=<prefix> [--no-lily582]
## Writes <prefix>.png: hop pad from above and below, pond, fountain; pond edge, stream, stump, stump top.
class FakeLevel extends Node3D:      # what gardens.gd asks of the level, as far as these two isles need it
	var checkpoints := []; var crate_spots := []; var pickup_spots := []; var debug_spots := {}
	func island(_n, r: Rect2, y: float, _c, _t = 0.0) -> void:
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(r.size.x, 0.5, r.size.y); mi.mesh = b; mi.position = Vector3(r.get_center().x, y - 0.25, r.get_center().y); add_child(mi)
	func railing(_a, _b, _c, _d, _y) -> void: pass
	func prop(_n, _p, _yaw = 0.0, _s = 1.0, _c = true): return null
	func hint_sign(_t, _p, _y = 0.0) -> void: pass

const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/l582"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 4, H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position = Vector3(-42, 6.5, -52)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var G = load("res://scripts/level/areas/gardens.gd"); var K = load("res://scripts/level/gardens/garden_kit.gd").new(w); var life = load("res://scripts/level/gardens/garden_life.gd").new(); w.add_child(life)
	var L := FakeLevel.new(); w.add_child(L)
	G._conservatory(L, K, life); G._hive_grove(L, K, life); K.flush()
	await _skip(9)
	var p := Vector3(-41, 9.0, -53.8)
	await _shot(p, Vector3(0.6, 0.75, 1), 5.0)
	await _shot(p + Vector3(0, -0.6, 0), Vector3(0.7, -0.25, 1), 5.2)
	await _shot(Vector3(-41.5, 9.3, -43), Vector3(1, 0.42, 0.12), 4.1)
	await _shot(Vector3(-41.5, 9.7, -43), Vector3(1, 0.45, 0.12), 2.2)
	n = 0
	await _shot(Vector3(-41.5, 9.05, -41.5), Vector3(0.5, 0.9, 0.6), 1.6, H)
	await _shot(Vector3(-46.0, 8.95, -36.5), Vector3(0.7, 0.7, -0.75), 2.6, H)
	await _shot(Vector3(-47.0, 10.6, -60.6), Vector3(0.8, 0.45, 0.6), 3.4, H)
	await _shot(Vector3(-47.0, 11.1, -60.6), Vector3(0.6, 1.0, 0.6), 1.8, H)
	out.save_png(pre + ".png"); print("[lily582] saved ", pre, ".png")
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
