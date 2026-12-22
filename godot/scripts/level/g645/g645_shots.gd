extends SceneTree
## g645 stills (dev only): the bots on a bare floor under the game's own sky, sun and grade, before (top) and after (bottom).
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g645/g645_shots.gd -- --shots=<out.png> [--dist=2.0] [--turn=0.4]
## `--measure` (with a far --dist, say 8) draws each bot from four sides twice, with it and without it, for art/enemies/g645_measure.py
## (is the bot as bright, and is its outline the same, as before?).
## Roller, Plated Roller, work crew, hornet, and the roller's ball from the side.
class Dummy extends CharacterBody3D:
	var since_dash := 9.0
	var hull := 5
	var src := ""
	func claim_aim(_b, _t) -> bool: return true
	func enemy_shot(_a, _b) -> void: pass
	func hurt_player(_a, _b) -> void: pass
	func float_text(_a, _b, _c, _d) -> void: pass
const W := 400
const H := 420
var cam: Camera3D
var pl: Dummy
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return d

func _run() -> void:
	var G = load("res://scripts/level/g645/g645.gd")
	load("res://scripts/level/seam501/seam501.gd").warm()
	root.size = Vector2i(W, H)
	out = Image.create(W * 5, H * 2, false, Image.FORMAT_RGB8)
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
	var d := float(_arg("dist", "2.5")); var t := float(_arg("turn", "0.4"))
	var held := []          # the shared materials must outlive the bots
	for k in ["roller", "crew_roller", "hornet"]: held.append(load("res://models/%s.glb" % k).instantiate())
	var ms := OS.get_cmdline_user_args().has("--measure")
	if ms: out = Image.create(W * 32, H * 2, false, Image.FORMAT_RGB8)
	for row in 2:
		G.ON = row == 1; G.warm(); n = 0
		if ms:
			for k in [["enemy_roller", false], ["enemy_roller", true], ["enemy_crew_roller", false], ["enemy_hornet", false]]:
				var b := _bot(k[0], k[1]); await _hold(b)
				for q in 4:
					for on in [true, false]: b.visible = on; await _shot(b.center(), Vector3(sin(t + q * PI * 0.5), 0.25, cos(t + q * PI * 0.5)), d, row * H)
				b.free()
			continue
		for k in [["enemy_roller", false, t], ["enemy_roller", true, t], ["enemy_crew_roller", false, t], ["enemy_hornet", false, t], ["enemy_roller", false, t + 1.2]]:
			var b := _bot(k[0], k[1]); await _hold(b)
			var c: Vector3 = b.center() + Vector3(0, 0.0 if k[0] == "enemy_hornet" else 0.2, 0)
			await _shot(c, Vector3(sin(k[2]), 0.25, cos(k[2])), d, row * H)
			b.free(); print("[g645] shot ", row, " ", n)
	for h in held: h.free()
	out.save_png(_arg("shots", "/tmp/g645.png")); print("[g645] saved")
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

func _shot(at: Vector3, from: Vector3, d: float, y := 0) -> void:
	cam.position = at + from.normalized() * d; cam.look_at(at); cam.reset_physics_interpolation()
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, y)); n += 1
