extends SceneTree
## stall584 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/stall584/stall584_shots.gd -- --shots=<prefix> [--no-stall584]
## Writes <prefix>.png: balloon whole, cabin, fins, nose; fish stall whole, counter, awning, crate.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c556"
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
	var S = load("res://scripts/level/stall584/stall584.gd"); var RL = load("res://scripts/level/routes/routes_look.gd")
	for e in [["dk_blimp", Vector3(0, 4.2, 0)], ["dk_fish_stall", Vector3(12, 0, 0)]]:
		var m: Mesh = S.shape(e[0], RL.kit("res://models/dockskit/" + e[0] + ".glb").mesh); _mi(w, m, null, e[1])
		var tr := 0
		for i in m.get_surface_count(): tr += (m.surface_get_array_index_len(i) if m.surface_get_array_index_len(i) > 0 else m.surface_get_array_len(i)) / 3
		print("[stall584] ", e[0], " ", tr, " triangles ", m.get_aabb())
	await _skip(9)
	await _shot(Vector3(0, 4.0, 0), Vector3(1, 0.05, -0.75), 11.0)
	await _shot(Vector3(0, 1.75, 0.2), Vector3(1, 0.1, 0.5), 4.2)
	await _shot(Vector3(0, 4.0, 3.2), Vector3(0.7, 0.35, 1), 5.0)
	await _shot(Vector3(0, 4.2, -3.6), Vector3(0.8, 0.1, -1), 3.2)
	n = 0
	await _shot(Vector3(12.1, 1.15, 0), Vector3(-0.35, 0.2, 1), 4.6, H)
	await _shot(Vector3(12.45, 1.12, 0.1), Vector3(0.35, 0.75, 1), 1.25, H)
	await _shot(Vector3(12.8, 1.9, 0.5), Vector3(-0.5, -0.1, 1), 1.9, H)
	await _shot(Vector3(13.3, 0.4, 0.3), Vector3(0.4, 0.45, 1), 2.0, H)
	out.save_png(pre + ".png"); print("[stall584] saved ", pre, ".png")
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
