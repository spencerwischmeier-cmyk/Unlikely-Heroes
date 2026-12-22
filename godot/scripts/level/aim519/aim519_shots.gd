extends SceneTree
## aim519 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/aim519/aim519_shots.gd -- --shots=<prefix> [--no-aim519]
## Writes <prefix>.png: the slam rings, one edge close, aim lines close and from 32 m.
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
	var pre := "/tmp/a519"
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
	var A = load("res://scripts/level/aim519/aim519.gd")
	# the slam ring with its dark ring and the pair's inner ring, as cranebot, boss439 and boss495 build them
	var wm := _mat(Color(1, 0.19, 0.12, 0.7)); var im := _mat(Color(0.05, 0.03, 0.03, 0.52)); im.render_priority = -1
	var hoops := []
	for d in [[1.72, 2.48, 0.03, im], [1.9, 2.3, 0.05, wm], [0.95, 1.25, 0.05, wm]]:
		var tm := TorusMesh.new(); tm.inner_radius = d[0]; tm.outer_radius = d[1]; tm.rings = 48
		var h := MeshInstance3D.new(); h.mesh = tm; h.material_override = d[3]; h.scale = Vector3(1, 0.05, 1); h.position.y = d[2]; w.add_child(h); hoops.append(h)
		if d[3] == im: A.ink(h, im, d[0], d[1])
		else: A.ring(h, wm, d[0], d[1])
	await _skip(3)
	await _shot(Vector3.ZERO, Vector3(0.2, 0.45, 1), 8.0)
	await _shot(Vector3(1.6, 0, 1.0), Vector3(0.2, 0.5, 1), 2.6)
	for h in hoops: h.visible = false
	# a hornet's aim line and three of the fan's, close and from far off
	var lines := []
	for i in 4:
		var cm := CylinderMesh.new(); var r := 0.018 if i == 0 else 0.025; cm.top_radius = r; cm.bottom_radius = r; cm.height = 1.0; cm.radial_segments = 6; cm.rings = 1
		var mi2 := MeshInstance3D.new(); mi2.mesh = cm; var m := _mat(Color(1, 0.15, 0.1, 0.6) if i == 0 else Color(1, 0.3, 0.1, 0.6)); m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mi2.material_override = m; w.add_child(mi2); A.line(mi2); A.tint(mi2, m)
		var a := Vector3(-3, 2.6, -2) if i == 0 else Vector3(3, 1.8, -4); var z := Vector3(-0.5, 1.0, 3) if i == 0 else Vector3(-1.5 + i * 1.4, 0.9, 3.4)
		mi2.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (z - a).normalized())).scaled_local(Vector3(1.8, a.distance_to(z), 1.8)), (a + z) * 0.5); lines.append(mi2)
	await _skip(3)
	await _shot(Vector3(0.4, 1.1, 1.4), Vector3(0.15, 0.2, 1), 4.0)
	await _shot(Vector3(0, 1.4, 0), Vector3(-0.5, 0.2, 1), 32.0)
	out.save_png(pre + ".png"); print("[aim519] saved ", pre, ".png")
	quit()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = c
	return m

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
