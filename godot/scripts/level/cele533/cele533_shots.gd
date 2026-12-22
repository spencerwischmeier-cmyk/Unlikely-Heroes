extends SceneTree
## cele533 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/cele533/cele533_shots.gd -- --shots=<prefix> [--no-cele533]
## Writes <prefix>.png: the scrap gathering at a gun, the flash, a loot crate and a firework climbing.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/q533"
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
	var C = load("res://scripts/level/cele533/cele533.gd")
	var show_: Node = load("res://scripts/systems/levelup_show.gd").new()
	show_._ensure_meshes()
	var col := Color(0.3, 0.8, 1.0); var m = C.mat(show_._mat(col), col)
	for i in 16:
		var bit := _mi(w, show_.bit_meshes[i % 4], m, Vector3(cos(i * TAU / 16) * 0.75, 1.0 + 0.3 * sin(i * 2.4), sin(i * TAU / 16) * 0.75)); bit.rotation = Vector3(i * 1.3, i * 0.7, i * 2.1)
	var sm := SphereMesh.new(); sm.radius = 0.2; sm.height = 0.4; sm.radial_segments = 12; sm.rings = 6
	var core := _mi(w, sm, show_._mat(col), Vector3(0, 1, 0)); core.transparency = 0.35; C.glow(core, col, false)
	await _skip(9); await _shot(Vector3(0, 1.0, 0), Vector3(0.1, 0.35, 1), 3.2)
	var fm := SphereMesh.new(); fm.radius = 0.25; fm.height = 0.5; fm.radial_segments = 12; fm.rings = 6
	var fl_ := _mi(w, fm, show_._mat(Color.WHITE), Vector3(10, 1, 0)); C.glow(fl_, Color.WHITE, true); fl_.scale = Vector3.ONE * 1.6; fl_.transparency = 0.3
	await _shot(Vector3(10, 1.0, 0), Vector3(0.1, 0.15, 1), 3.2)
	show_.free()
	var cr = load("res://scripts/systems/crates.gd").Crate.new(); w.add_child(cr); cr.position = Vector3(20, 0, 0)
	await _skip(3); await _shot(Vector3(20, 0.5, 0), Vector3(0.45, 0.3, 1), 2.6)
	var rk := SphereMesh.new(); rk.radius = 0.18; rk.height = 0.36; rk.radial_segments = 8; rk.rings = 4
	var rm2 := StandardMaterial3D.new(); rm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm2.albedo_color = Color(1.0, 0.76, 0.3).lightened(0.3)
	C.rocket(_mi(w, rk, rm2, Vector3(30, 9, 0)), Color(1.0, 0.76, 0.3))
	await _shot(Vector3(30, 8, 0), Vector3(0, -0.2, 1), 9.0)
	out.save_png(pre + ".png"); print("[cele533] saved ", pre, ".png")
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
