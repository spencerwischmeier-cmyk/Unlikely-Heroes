extends SceneTree
## g753 stills (dev only): the five enemies up close, top row in the sun, bottom row in shade, under the game's own sky, sun and grade.
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g753/g753_shots.gd -- --shots=<out.png> [--turn=0.4] [--zoom=1.0] [--only=roller,plated,crew,hornet,crane,magnet]
## The shade is a wall that only casts a shadow; sky light and reflections stay as they are.
class Dummy extends CharacterBody3D:
	var since_dash := 9.0
	var hull := 5
	var src := ""
	func claim_aim(_b, _t) -> bool: return true
	func enemy_shot(_a, _b) -> void: pass
	func hurt_player(_a, _b) -> void: pass
	func float_text(_a, _b, _c, _d) -> void: pass
const W := 640
const H := 560
var cam: Camera3D
var pl: Dummy
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return d

func _run() -> void:
	load("res://scripts/level/seam501/seam501.gd").warm()
	load("res://scripts/level/g645/g645.gd").warm()
	load("res://scripts/level/g753/g753.gd").warm()
	root.size = Vector2i(W, H)
	var want := _arg("only", "roller,plated,crew,hornet,crane").split(",")
	out = Image.create(W * want.size(), H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	var to_sun: Vector3 = mn.sun.basis.z
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	var wall := MeshInstance3D.new(); var wb := BoxMesh.new(); wb.size = Vector3(60, 60, 0.5); wall.mesh = wb
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; w.add_child(wall)
	wall.look_at_from_position(to_sun * 26.0, Vector3.ZERO)
	pl = Dummy.new(); w.add_child(pl); pl.position = Vector3(0, 0, 14)
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	Engine.set_meta("bot_variant", 1)
	var z := float(_arg("zoom", "1.0")); var t := float(_arg("turn", "0.4"))
	var held := []          # the shared materials must outlive the bots
	for k in ["roller", "crew_roller", "hornet"]: held.append(load("res://models/%s.glb" % k).instantiate())
	var SRC := {"roller": "enemy_roller", "plated": "enemy_roller", "crew": "enemy_crew_roller", "hornet": "enemy_hornet"}
	for i in want.size():
		var k := want[i]
		var b: Node3D
		var at: Vector3
		var d := 3.6
		if k == "crane" or k == "magnet":
			b = await _crane(); at = Vector3(0, 2.2, 0); d = 11.0
			if k == "magnet": at = b.magnet.global_position + Vector3(0, 0.5, 0); d = 6.0
		else:
			b = _bot(SRC[k], k == "plated"); await _hold(b)
			at = b.center() + Vector3(0, 0.0 if k == "hornet" else 0.35, 0)
		for row in 2:
			wall.visible = row == 1; n = i
			await _shot(at, Vector3(sin(t), 0.25, cos(t)), d / z, row * H)
		b.free(); print("[g753] ", k)
	for h in held: h.free()
	out.save_png(_arg("shots", "/tmp/g753.png")); print("[g753] saved")
	quit()

func _crane() -> Node3D:
	var b: Node3D = load("res://scripts/cranebot.gd").new(); b.combat = pl; b.player = pl; current_scene.add_child(b)
	await _hold(b)
	b.visible = true; b.global_position = Vector3.ZERO; b.magnet.visible = true; b.cable.visible = true
	var tp: Vector3 = b.tip.global_position
	b.magnet.global_position = tp - Vector3(0, 1.4, 0)
	b.cable.global_position = tp - Vector3(0, 0.7, 0); b.cable.scale = Vector3(1, 1.4, 1)
	for o in b.outriggers: o.visible = true
	b.reset_physics_interpolation()
	return b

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
