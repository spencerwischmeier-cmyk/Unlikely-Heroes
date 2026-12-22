extends SceneTree
## way521 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/way521/way521_shots.gd -- --shots=<prefix> [--no-way521]
## Writes <prefix>.png: the objective beacon at 9 m, its stone, its floor ring, and from 45 m.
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
	var pre := "/tmp/w521"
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
	var sh := CylinderMesh.new(); sh.top_radius = 0.9; sh.bottom_radius = 1.3; sh.height = 34.0
	sh.radial_segments = 10; sh.rings = 1; sh.cap_top = false; sh.cap_bottom = false
	var gem := SphereMesh.new(); gem.radius = 0.6; gem.height = 1.7; gem.radial_segments = 4; gem.rings = 2
	var ring := TorusMesh.new(); ring.inner_radius = 1.45; ring.outer_radius = 1.7; ring.rings = 24; ring.ring_segments = 4
	var way: Node = load("res://scripts/systems/wayfinding.gd").new()
	var sm := ShaderMaterial.new(); sm.shader = way._shader(); sm.set_shader_parameter("col", Color(1.0, 0.68, 0.12)); way.free()
	var gm2 := StandardMaterial3D.new(); gm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm2.albedo_color = Color(1.0, 0.82, 0.3)
	var ps := []
	for d in [[sh, sm, 17.0], [gem, gm2, 4.0], [ring, gm2, 0.12]]:
		var x := MeshInstance3D.new(); x.mesh = d[0]; x.material_override = d[1]; x.position.y = d[2]; w.add_child(x); ps.append(x)
	load("res://scripts/level/way521/way521.gd").beacon(ps[0], ps[1], ps[2])
	ps[1].rotation.y = 0.5
	await _skip(3)
	await _shot(Vector3(0, 2.4, 0), Vector3(0.2, 0.15, 1), 9.0)
	await _shot(Vector3(0, 4.0, 0), Vector3(0.2, 0.05, 1), 3.2)
	await _shot(Vector3(0.6, 0.1, 0.8), Vector3(0.2, 0.6, 1), 3.4)
	await _shot(Vector3(0, 6, 0), Vector3(0.2, 0.03, 1), 45.0)
	out.save_png(pre + ".png"); print("[way521] saved ", pre, ".png")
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
