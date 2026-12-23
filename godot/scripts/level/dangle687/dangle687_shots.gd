extends SceneTree
## dangle687 stills (dev only), under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/dangle687/dangle687_shots.gd -- --shots=<prefix> [--no-dangle687]
## Writes <prefix>.png: a slab's rim with spikes, roots and pipes, then each up close.
const W := 640
const H_ := 480
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/dg"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H_)
	out = Image.create(W * 3, H_ * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(16, 1, 6); mi.mesh = bm; mi.position = Vector3(0, 4.75, -1.5); w.add_child(mi)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.6, 0.57, 0.52); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var B: Node = load("res://scripts/level/below84/below84.gd").new(); var M = load("res://scripts/mats.gd")
	var at := Node3D.new(); w.add_child(at)
	var rng := RandomNumberGenerator.new(); rng.seed = 3; var sp := []; var ro := []; var pi := []; var la := []
	for i in 5:
		var h := 2.0 + 0.6 * ((i * 2) % 5); var q := 0.8 + 0.14 * i
		sp.append([Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3(q, h, q)), Vector3(-6 + i * 2.6, 4.5 - h * 0.5, 0)), Color(0.9, 0.87, 0.85)])
	for i in 3:
		var l: float = [2.0, 3.5, 5.0][i]; ro.append([Transform3D(Basis(Vector3.UP, i * 2.0).scaled(Vector3(1, l, 1)), Vector3(2.8 + i * 0.35, 4.5 - l * 0.5, 0.2)), Color(0.55, 0.45, 0.32).lerp(Color(0.38, 0.5, 0.3), i * 0.5)])
	for i in 2:
		var l: float = [1.4, 2.6][i]; var p := Vector3([-2.1, 6.0][i], 4.5, 0.3)
		pi.append([Transform3D(Basis().scaled(Vector3(1, l, 1)), p - Vector3(0, l * 0.5, 0)), Color(0.34, 0.38, 0.44)]); la.append([Transform3D(Basis(), p - Vector3(0, l + 0.12, 0)), Color.WHITE])
	var mats := []
	for c in [[Color(0.5, 0.47, 0.5), 0.0, 0.92], [Color.WHITE, 0.0, 1.0], [Color.WHITE, 0.5, 0.5]]: var m = M.std(c[0], c[1], c[2]).duplicate(); m.vertex_color_use_as_albedo = true; mats.append(m)
	B._mm(B._cone(0.5, 0.02, 5), mats[0], sp, "UnderSpikes"); B._mm(B._cone(0.07, 0.015, 4), mats[1], ro, "UnderRoots"); B._mm(B._cone(0.16, 0.16, 6), mats[2], pi, "UnderPipes")
	var lm := SphereMesh.new(); lm.radius = 0.2; lm.height = 0.4; lm.radial_segments = 6; lm.rings = 3
	B._mm(lm, M.glow(Color(1.0, 0.72, 0.38), 3.0), la, "UnderLamps")
	var S: Node = load("res://scripts/level/sky171/sky171.gd").new(); var D = load("res://scripts/level/dangle687/dangle687.gd")
	var sm: MultiMeshInstance3D = B.get_node("UnderSpikes"); sm.multimesh.mesh = D.spike(S._rock_mesh(0.5, 0.03, 1.0, 5))
	var rock := ShaderMaterial.new(); rock.shader = load("res://scripts/level/keel544/keel544.gd").shader(load("res://shaders/sky171_rock.gdshader")); sm.material_override = rock
	D.dress(B)
	var G: Node = load("res://scripts/level/glow170/glow170.gd").new()
	if D.ON: var cut: Node = D.new(); cut._cut(B.get_node("UnderLamps")); cut.free()
	for c in B.get_children(): for m in G._mats_of(c): if m is StandardMaterial3D and m.emission_enabled: G._one(m)      # calmed as the level's neon is
	G.free()
	for c in B.get_children(): c.owner = null; B.remove_child(c); at.add_child(c)
	B.free(); S.free()
	await _skip(9)
	await _shot(Vector3(0, 3.2, 0), Vector3(0.2, -0.05, 1), 13.0)
	await _shot(Vector3(-0.8, 3.3, 0), Vector3(-0.3, -0.05, 1), 4.6)
	await _shot(Vector3(4.4, 3.3, 0), Vector3(0.3, 0.1, 1), 3.4)
	n = 0
	await _shot(Vector3(3.15, 3.4, 0), Vector3(-0.3, 0.1, 1), 2.4, H_)
	await _shot(Vector3(-2.1, 3.3, 0.3), Vector3(0.4, 0.1, 1), 2.0, H_)
	await _shot(Vector3(6.0, 1.9, 0.3), Vector3(-0.3, -0.2, 1), 1.3, H_)
	out.save_png(pre + ".png"); print("[dangle687] saved ", pre, ".png ", sm.multimesh.mesh.surface_get_array_index_len(0) / 3 if sm.multimesh.mesh is ArrayMesh else 0)
	quit()

func _skip(k: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in k: await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame

func _shot(at: Vector3, from: Vector3, d: float, y := 0) -> void:
	cam.position = at + from.normalized() * d; cam.look_at(at); cam.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i(0, 0, W, H_), Vector2i(n * W, y)); n += 1
