extends SceneTree
## post534 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/post534/post534_shots.gd -- --shots=<prefix> [--no-post534]
## Writes <prefix>.png: a street lamp, its head, the porch cog and a crew barricade.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/p534"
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
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.13, 0.14, 0.17); dark.metallic = 0.4; dark.roughness = 0.6
	var M = load("res://scripts/mats.gd"); var P = load("res://scripts/level/post534/post534.gd")
	var pc := CylinderMesh.new(); pc.top_radius = 0.07; pc.bottom_radius = 0.1; pc.height = 3.2; pc.radial_segments = 8
	var s := SphereMesh.new(); s.radius = 0.2; s.height = 0.4
	P.lamp(_mi(w, pc, dark, Vector3(0, 1.6, 0)), _mi(w, s, M.glow(Color(1, 0.7, 0.4), 6.0), Vector3(0, 3.25, 0)))
	await _skip(9); await _shot(Vector3(0, 1.8, 0), Vector3(0.1, 0.05, 1), 5.6); await _shot(Vector3(0, 3.2, 0), Vector3(0.1, -0.1, 1), 1.7)
	var brass: Material = M.std(Color(0.85, 0.6, 0.25), 1.0, 0.3)
	var gm2 := CylinderMesh.new(); gm2.top_radius = 0.24; gm2.bottom_radius = 0.24; gm2.height = 0.08
	var g0 := _mi(w, gm2, brass, Vector3(10, 0.6, 0)); var teeth := []
	for i in 10:
		var tb := BoxMesh.new(); tb.size = Vector3(0.08, 0.08, 0.06)
		var t := _mi(w, tb, brass, Vector3(10 + cos(i * TAU / 10) * 0.27, 0.6, sin(i * TAU / 10) * 0.27)); t.rotation.y = -i * TAU / 10; teeth.append(t)
	P.gear(g0, teeth)
	await _shot(Vector3(10, 0.6, 0), Vector3(0.2, 0.9, 1), 1.2)
	var bc = load("res://scripts/crew_barricade.gd").new(); w.add_child(bc); bc.position = Vector3(20, 0, 0); bc.set_process(false); bc.set_physics_process(false)
	await _skip(3); bc.model.position.y = 0.0; await _shot(Vector3(20.2, 0.9, 0), Vector3(0.3, 0.2, 1), 3.4)
	out.save_png(pre + ".png"); print("[post534] saved ", pre, ".png")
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
