extends SceneTree
## spark516 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/spark516/spark516_shots.gd -- --shots=<prefix> [--no-spark516]
## Writes <prefix>.png: an enemy's shot from the side and head on, the pop of a hit, the pop of a kill.
class Dummy extends CharacterBody3D:
	var since_dash := 9.0
	var hull := 5
	var src := ""
	func claim_aim(_b, _t) -> bool: return true
	func enemy_shot(_a, _b) -> void: pass
	func hurt_player(_a, _b) -> void: pass
	func float_text(_a, _b, _c, _d) -> void: pass
const W := 480
const H := 400
var cam: Camera3D
var pl: Dummy
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/k516"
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
	pl = Dummy.new(); w.add_child(pl); pl.position = Vector3(0, 0, 14)
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	Engine.set_meta("bot_variant", 1)
	var fx: Node = root.get_node("FX")
	var X59: GDScript = load("res://scripts/systems/fx59.gd")
	if not is_instance_valid(X59.I): var x: Node = X59.new(); w.add_child(x); await physics_frame
	var x59: Node = X59.I
	await _skip(20)
	for q in root.find_children("*", "MeshInstance3D", true, false):
		if q.mesh is QuadMesh and q.is_visible_in_tree(): print("quad ", q.get_path(), " ", q.global_position, " ", q.material_override); q.visible = false
	for k in 2:          # an enemy's shot from the side and coming at the lens
		var bolt := MeshInstance3D.new(); var cap := CapsuleMesh.new(); cap.radius = 0.05; cap.height = 1.0; bolt.mesh = cap
		var g := StandardMaterial3D.new(); g.albedo_color = Color.BLACK; g.emission_enabled = true; g.emission = Color(1.0, 0.25, 0.15); g.emission_energy_multiplier = 8.0
		bolt.material_override = g; w.add_child(bolt); bolt.position = Vector3(0, 1.3, 0)
		bolt.global_basis = Basis(Quaternion(Vector3.UP, Vector3(0, 0, 1))).scaled(Vector3(1.4, 0.7, 1.4))
		x59._dress(bolt)
		await _skip(2)
		if k == 0: await _shot(Vector3(0, 1.3, -0.6), Vector3(1, 0.2, 0.3), 4.0)
		else: await _shot(Vector3(0, 1.3, 0), Vector3(0.25, 0.08, 1), 4.0)
		bolt.free()
	cam.position = Vector3(1, 1.6, 4); cam.look_at(Vector3(0, 1.3, 0)); cam.reset_physics_interpolation()
	x59._pop(Vector3(0, 1.3, 0), Color(1.0, 0.92, 0.65), 0.55, 0.07)
	await _shot(Vector3(0, 1.3, 0), Vector3(0.25, 0.08, 1), 4.0)
	await _skip(20)
	x59._pop(Vector3(0, 1.3, 0), Color(1.0, 0.92, 0.65), 0.9, 0.07); fx.hit_sparks(Vector3(0, 1.3, 0), Vector3(0, 0, -1), Color(1.0, 0.9, 0.55), 5)
	await process_frame
	await _shot(Vector3(0, 1.3, 0), Vector3(0.25, 0.08, 1), 4.0)
	out.save_png(pre + ".png"); print("[spark516] saved ", pre, ".png")
	quit()

func _bot(s: String, plated: bool) -> Node3D:
	seed(5)
	var b: Node3D = load("res://scripts/%s.gd" % s).new()
	if plated: b.plated = true
	b.combat = pl; b.player = pl
	current_scene.add_child(b); b.global_position = Vector3.ZERO
	return b

func _hold(b: Node3D) -> void:
	RenderingServer.render_loop_enabled = false
	for i in 40: await physics_frame
	RenderingServer.render_loop_enabled = true
	b.process_mode = Node.PROCESS_MODE_DISABLED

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
