extends SceneTree
## metal507 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/metal507/metal507_shots.gd -- --shots=<prefix> [--no-metal507]
## Writes <prefix>.png: the Crane Bot's jib, the crew's riveter arm, a barricade (already textured, unchanged) and the bits a bot bursts into.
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
	var pre := "/tmp/m507"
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
	var b: Node3D = load("res://scripts/cranebot.gd").new(); b.combat = pl; b.player = pl; w.add_child(b)
	await _hold(b); b.visible = true; b.global_position = Vector3.ZERO; b.reset_physics_interpolation()
	var bm2: Node3D = b.boom
	await _shot(bm2.global_transform * Vector3(0, 0, 3.0), Vector3(0.9, 0.25, 0.5), 5.0)
	b.free()
	b = _bot("enemy_crew_roller", false); await _hold(b)
	var arm: Node3D = b.find_child("arm", true, false)
	await _shot(arm.global_transform * Vector3(-0.05, -0.1, 0.3), Vector3(-0.8, 0.35, 0.5), 1.3)
	b.free()
	b = load("res://scripts/crew_barricade.gd").new(); w.add_child(b); await _hold(b)
	b.model.position.y = 0.0; b.model.reset_physics_interpolation()
	await _shot(Vector3(0, 0.75, 0), Vector3(0.5, 0.3, 0.9), 2.6)
	b.free()
	var SB := load("res://scripts/chars/scrap_burst.gd"); SB._load_bits()
	var x := 0
	for k in ["sprocket", "bolt", "nut", "spring", "sprocket_small", "plate", "plate_bent"]:
		if not SB._meshes.has(k): continue
		var c := MeshInstance3D.new(); c.mesh = SB._meshes[k][0]; c.material_override = SB._meshes[k][1]; w.add_child(c)
		c.position = Vector3((x % 4) * 0.34 - 0.5, 0.65 - (x / 4) * 0.36, 0); c.rotation = Vector3(0.9, 0.5, 0.2); x += 1
	await _shot(Vector3(0, 0.45, 0), Vector3(0.1, 0.3, 1), 1.9)
	out.save_png(pre + ".png"); print("[metal507] saved ", pre, ".png")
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
