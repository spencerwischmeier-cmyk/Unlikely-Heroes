extends SceneTree
## beam562 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/beam562/beam562_shots.gd -- --shots=<prefix> [--no-beam562]
## Writes <prefix>.png: car, radio, scarecrow, scrap Dodger; windmill, telescope, engine, oil tank.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c562"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 4, H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var MB = load("res://scripts/level/mast/mast_build.gd")
	var L: Node3D = load("res://scripts/level_skyharbor.gd").new()
	var fx: Node3D = load("res://scripts/level/mast/mast_fx.gd").new()
	var dish := Node3D.new(); L.dish_pivot = dish
	MB._dish_beam(L, fx)
	w.add_child(dish); dish.position = Vector3(0, 12, 0); dish.rotation = Vector3(-0.5, 0.4, 0)
	fx.beam.visible = true
	for m in fx.beam_mats: m.set_shader_parameter("power", 1.0)
	for i in fx.beam_rings.size():
		var u: float = (i + 0.4) / 5.0; fx.beam_rings[i].position.z = 2.0 + u * 46.0; fx.beam_rings[i].scale = Vector3.ONE * lerpf(0.9, 3.2, u)
	var g := Node3D.new(); w.add_child(g)
	MB._gust(g, fx, "x", Rect2(-30, 0, 4, 8), 0.0, 4.0, Vector3(0, 0, 1), 4.5, 6.0, 0.0, [], Vector3.ZERO)
	fx.gusts[0].parts.emitting = true; fx.gusts[0].parts.preprocess = 0.7; fx.gusts[0].parts.restart()
	await _skip(40)
	var mid: Vector3 = dish.global_transform * Vector3(0, 0, 25)
	await _shot(mid, Vector3(1, 0.0, 0.3), 62.0)
	await _shot(dish.global_transform * Vector3(0, 0, 6), Vector3(1, 0.1, 0.2), 14.0)
	await _shot(dish.global_transform * Vector3(0, 0, 44), Vector3(1, -0.2, -0.3), 22.0)
	await _shot(Vector3(-28, 2, 6), Vector3(1, 0.2, 0.2), 7.0)
	n = 0
	await _shot(dish.global_transform * Vector3(0, 0, 14), Vector3(0.5, -0.4, -1), 20.0, H)
	await _shot(dish.global_transform * Vector3(0, 0, 20), Vector3(0.9, -0.5, 0.0), 9.0, H)
	await _shot(mid, Vector3(0.2, -0.3, -1), 140.0, H)
	await _shot(Vector3(-28, 2, 4), Vector3(0.3, 0.3, 1), 9.0, H)
	out.save_png(pre + ".png"); print("[beam562] saved ", pre, ".png")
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
