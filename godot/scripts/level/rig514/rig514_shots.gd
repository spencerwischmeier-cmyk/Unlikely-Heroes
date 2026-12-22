extends SceneTree
## rig514 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/rig514/rig514_shots.gd -- --shots=<prefix> [--no-rig514]
## Writes <prefix>.png: the Crane Bot on its outriggers, one from the front and the side, the jib's mount on the cab roof.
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
	var pre := "/tmp/r514"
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
	var b: Node3D = load("res://scripts/cranebot.gd").new(); b.combat = pl; b.player = pl; w.add_child(b)
	RenderingServer.render_loop_enabled = false
	for i in 40: await physics_frame
	RenderingServer.render_loop_enabled = true
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b.visible = true; b.global_position = Vector3.ZERO; b.magnet.visible = true; b.cable.visible = true
	var tp: Vector3 = b.tip.global_position
	var g := tp - Vector3(0, 1.4, 0); b.magnet.global_position = g
	b.cable.global_position = tp - Vector3(0, 0.7, 0); b.cable.scale = Vector3(1, 1.4, 1)
	for o in b.outriggers: o.visible = true
	b.reset_physics_interpolation()
	var f: Vector3 = b.turn.global_basis.z
	var r: Vector3 = b.turn.global_basis.x
	await _shot(Vector3(0, 1.6, 0), f + r * 0.6 + Vector3(0, 0.2, 0), 11.0)
	await _shot(Vector3(2.4, 0.7, 1.9), Vector3(0.5, 0.25, 1), 2.6)
	await _shot(Vector3(2.4, 0.7, 1.9), Vector3(1, 0.45, 0.1), 2.6)
	b.boom.position = Vector3(0, b.JIB_UP - 1.6, b.JIB_Z)
	await _shot(b.stub.global_position, f + r * 0.7 + Vector3(0, 0.45, 0), 3.0)
	out.save_png(pre + ".png"); print("[rig514] saved ", pre, ".png")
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
