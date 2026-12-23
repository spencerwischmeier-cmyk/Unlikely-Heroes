extends SceneTree
## g743 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g743/g743_shots.gd -- --shots=<prefix> [--only=ladder,bfly,rock,tram] [--no-g743]
## Writes <prefix>_<name>.png, four views in a row.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0
var w: Node3D
var pre := "/tmp/g743"

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): pre = a.get_slice("=", 1)
		if a.begins_with("--only="): only = Array(a.get_slice("=", 1).split(","))
	root.size = Vector2i(W, H)
	w = Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(80, 1, 80); mi.mesh = bm; mi.position.y = -0.5; w.add_child(mi)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	for k in ["ladder", "bfly", "rock", "tram"]:
		if not only.is_empty() and not only.has(k): continue
		out = Image.create(W * 4, H, false, Image.FORMAT_RGB8); n = 0
		await call("_" + k)
		out.save_png("%s_%s.png" % [pre, k]); print("[g743] saved ", k)
	quit()

func _ladder() -> void:
	var l: MeshInstance3D = load("res://scripts/level/life/life_props.gd").ladder(); l.scale = Vector3.ONE * 0.62; w.add_child(l)
	await _skip(9)
	await _shot(Vector3(0, 0.62, 0), Vector3(-0.7, 0.45, 1), 2.6)
	await _shot(Vector3(0, 0.62, 0), Vector3(-1, 0.15, 0.12), 2.6)
	await _shot(Vector3(0, 0.95, 0.1), Vector3(-0.5, 0.9, 0.7), 1.3)
	await _shot(Vector3(0, 0.62, 0), Vector3(0.6, 0.35, -1), 2.6)
	l.queue_free()

func _bfly() -> void:
	var p: CPUParticles3D = load("res://scripts/level/env422/env422_air.gd").butterflies()
	p.position = Vector3(0, 1.4, 0); p.seed = 7; p.use_fixed_seed = true; p.amount = 24; p.emission_box_extents = Vector3(0.9, 0.35, 0.9); w.add_child(p); p.emitting = true
	await _skip(30)
	for i in 4:
		await _shot(Vector3(0, 1.4, 0), Vector3(-0.5, 0.45, 1), 2.4 if i < 3 else 1.5)
		await _skip(5)
	p.queue_free()

## the mast gallery's keel seen from the landing below it, and the Roof Gardens' from the Market Terrace steps
func _rock() -> void:
	var R := load("res://scripts/level/g743/g743_rock.gd"); var on: bool = load("res://scripts/level/g743/g743.gd").ON
	var sky := ShaderMaterial.new(); sky.shader = load("res://scripts/level/keel544/keel544.gd").shader(load("res://shaders/sky171_rock.gdshader"))
	var M := load("res://scripts/mats.gd"); var sand: Material = M.std(Color(0.706, 0.569, 0.478), 0.0, 0.95)
	for i in 2:
		var r: float = [8.64, 6.72][i]
		var u := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r * 0.22; c.height = r * 1.7; c.radial_segments = 8; c.rings = 1
		u.mesh = R.rock(int(r * 100.0), r, r * 0.22, r * 1.7) if on else c; u.material_override = R.stone(Vector3(20, 0, -48) if i == 0 else Vector3(-60, 0, -5)) if on else (sky if i == 0 else sand)
		u.position = Vector3(i * 60.0, 6.8 - r * 0.85 + 3.0, 0); w.add_child(u)
		var d := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(18, 1.2, 18) if i == 0 else Vector3(18, 1.2, 14); d.mesh = b; d.position = Vector3(i * 60.0, 10.4, 0); w.add_child(d)
	await _skip(9)
	await _shot(Vector3(0, 6.5, 0), Vector3(0.9, 0.0, -0.35), 20.0)
	await _shot(Vector3(6.5, 7.5, -3), Vector3(1, -0.1, -0.2), 6.0)
	await _shot(Vector3(60, 6.5, 0), Vector3(0.6, -0.1, 0.9), 20.0)
	await _shot(Vector3(60, 7.5, 5.5), Vector3(0.3, -0.1, 1), 6.0)

## tipped as on the viaduct
func _tram() -> void:
	var m := MeshInstance3D.new(); m.mesh = load("res://scripts/level/layout/chaos.gd").mesh_of("tram_car")
	if not load("res://scripts/level/g743/g743.gd").ON:      # cam188's slate, as in the level
		for s in m.mesh.get_surface_count():
			var d := m.mesh.surface_get_material(s) as StandardMaterial3D
			if d and d.resource_name == "cx_dark": d = d.duplicate(); d.albedo_color = Color(0.3, 0.35, 0.42); d.metallic = 0.05; d.roughness = 0.65; m.mesh.surface_set_material(s, d)
	m.transform = Transform3D(Basis.from_euler(Vector3(0, 0.1, PI / 2)), Vector3(120, 1.3, 0)); w.add_child(m)
	var fl := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(30, 1, 30); fl.mesh = b; fl.position = Vector3(120, -0.5, 0); w.add_child(fl)
	await _skip(9)
	await _shot(Vector3(120, 1.3, 0), Vector3(1, 0.3, 0.7), 9.0)
	await _shot(Vector3(120, 1.2, 0.8), Vector3(1, 0.1, 0.5), 3.4)
	await _shot(Vector3(120, 1.2, -0.6), Vector3(1, 0.15, -0.3), 2.6)
	await _shot(Vector3(120, 1.2, -2.7), Vector3(1, 0.15, -0.4), 3.4)

func _skip(k: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in k: await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame

func _shot(at: Vector3, from: Vector3, d: float) -> void:
	cam.position = at + from.normalized() * d; cam.look_at(at); cam.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, 0)); n += 1
