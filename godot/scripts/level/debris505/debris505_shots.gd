extends SceneTree
## debris505 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/debris505/debris505_shots.gd -- --shots=<prefix> [--no-debris505]
## Writes <prefix>.png: the night shift's toolbox, the Plated Roller's brow and cheek, the hanging panel, the hook block, chunks.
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
	var pre := "/tmp/d505"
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
	pl = Dummy.new(); w.add_child(pl); pl.position = Vector3(0, 0, 14)
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	Engine.set_meta("bot_variant", 1)
	var b := _bot("enemy_crew_roller", false)
	await _hold(b); var tb: Node3D = b.find_child("loose495", true, false)
	if tb: await _shot(tb.global_position, tb.global_basis.orthonormalized() * Vector3(-0.5, 0.45, -0.9), 1.1)
	b.free()
	b = _bot("enemy_roller", true); await _hold(b)
	await _shot(b.center() + Vector3(0, 0.55, 0), b.global_basis * Vector3(0.7, 0.2, 0.8), 1.5)
	b.free()
	b = _bot("enemy_roller", false); await _hold(b)
	load("res://scripts/chars/hit_react.gd")._hang_panel(b, Vector3(-0.5, 0, -1))
	b.loose.rotation.z = 0.6
	await _shot(b.loose.global_position, (b.loose.global_position - b.center()).normalized() + Vector3(0.3, 0.3, 0), 1.0)
	b.free()
	b = _bot("enemy_roller", false); await _hold(b); b._cable_attach()
	await _shot(b.cable.global_position + Vector3(0, 0.35, 0), Vector3(0.6, 0.15, 0.8), 1.2)
	b.free()
	var fx: Node = root.get_node("FX")
	for i in 3:
		var c := MeshInstance3D.new(); c.mesh = fx._chunk_mesh; c.material_override = fx.load_chunk_mat(); w.add_child(c)
		c.position = Vector3(i * 0.32 - 0.32, 0.25, 0); c.rotation = Vector3(0.4 + i, i * 1.7, 0.3 * i)
	await _shot(Vector3(0, 0.25, 0), Vector3(0.2, 0.5, 1), 1.2)
	out.save_png(pre + ".png"); print("[debris505] saved ", pre, ".png")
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

func _shot(at: Vector3, from: Vector3, d: float) -> void:
	cam.position = at + from.normalized() * d; cam.look_at(at); cam.reset_physics_interpolation()
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, 0)); n += 1
