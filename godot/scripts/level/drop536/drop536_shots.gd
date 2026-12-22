extends SceneTree
## drop536 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/drop536/drop536_shots.gd -- --shots=<prefix> [--no-drop536]
## Writes <prefix>.png: the drop hook, the hauler's crate, the watering can and a circling gull.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/u536"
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
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var D = load("res://scripts/level/drop536/drop536.gd")
	var e = load("res://scripts/enemy.gd").new(); w.add_child(e); e.set_process(false); e.set_physics_process(false)
	e._cable_attach(); var cable: Node3D = e.cable; e.cable = null; cable.reparent(w); cable.top_level = false; cable.position = Vector3(0, 2, 0); cable.reset_physics_interpolation()
	var l48 = load("res://scripts/level/life48/life48.gd").new()
	var cm2 := BoxMesh.new(); cm2.size = Vector3(0.5, 0.4, 0.5); _mi(w, D.crate(cm2), l48._mat("crate", Color(0.52, 0.4, 0.26)), Vector3(10, 0.3, 0))
	var teal: Material = l48._mat("can", Color(0.35, 0.6, 0.55))
	var cb := BoxMesh.new(); cb.size = Vector3(0.22, 0.2, 0.28); var body := _mi(w, cb, teal, Vector3(20, 1, 0))
	var sb := BoxMesh.new(); sb.size = Vector3(0.05, 0.05, 0.3); var spout := _mi(w, sb, teal, Vector3(20, 1.08, 0.26)); spout.rotation.x = 0.4
	D.watering_can(body, spout); l48.free()
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.93, 0.93, 0.9); white.roughness = 0.9
	var sp := SphereMesh.new(); sp.radius = 0.5; sp.height = 1.0; sp.radial_segments = 8; sp.rings = 4
	var gb := _mi(w, sp, white, Vector3(30, 6, 0)); gb.scale = Vector3(0.22, 0.2, 0.5); var ws := []
	for sd in [-1, 1]:
		var piv := Node3D.new(); piv.position = Vector3(30 + 0.1 * sd, 6.05, 0); w.add_child(piv); piv.rotation.z = 0.25 * sd
		var wb := BoxMesh.new(); wb.size = Vector3(0.7, 0.025, 0.28); ws.append(_mi(piv, wb, white, Vector3(0.35 * sd, 0, 0)))
	D.gull(gb, ws)
	await _skip(9); await _shot(Vector3(0, 2.35, 0), Vector3(0.5, 0.1, 1), 1.5); await _shot(Vector3(10, 0.3, 0), Vector3(0.5, 0.5, 1), 1.5)
	await _shot(Vector3(20, 1.05, 0.1), Vector3(1, 0.35, 0.5), 1.0); await _shot(Vector3(30, 6, 0), Vector3(0.6, 0.6, 1), 2.4)
	out.save_png(pre + ".png"); print("[drop536] saved ", pre, ".png")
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
