extends SceneTree
## a768 (dev only): films the 2026-12-22 visuals on the PC renderer, one drawn frame at a time, with flashing full, REDUCED without a768 and
## REDUCED with it, for art/a768_flashes.py to count flashes in:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/a768/a768_bench.gd -- --quality=pc --a768-out=<dir> [--a768-do=jets,angry,board,smoke,beam]
## Writes <what>_<state>.rgb (raw frames) and films.json ([width, height, frames] of each).
var A768      # (loaded once the game's own singletons stand)
var W := 320
var H := 260
const STATES := [["full", false, true], ["reduced_before", true, false], ["reduced", true, true]]      # name, setting reduced, a768 on
var dir := "/tmp/a768"
var todo: PackedStringArray = ["jets", "angry", "board", "smoke", "beam"]
var w: Node3D
var cam: Camera3D
var films := {}

func _initialize() -> void: _run.call_deferred()

func _film(what: String, state: String, frames: int, step: Callable) -> void:
	var f := FileAccess.open("%s/%s_%s.rgb" % [dir, what, state], FileAccess.WRITE)
	for i in frames:
		if step.is_valid(): step.call(i / 60.0)
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		f.store_buffer(im.get_data())
	f.close()
	films["%s_%s" % [what, state]] = [W, H, frames]
	print("[a768] ", what, " ", state, " ", frames, " frames, ", Time.get_ticks_msec() / 1000, " s")

func _look(from: Vector3, at: Vector3, fov: float) -> void:
	cam.fov = fov; cam.global_position = from; cam.look_at(at); cam.reset_physics_interpolation()

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a768-out="): dir = a.get_slice("=", 1)
		elif a.begins_with("--a768-do="): todo = a.get_slice("=", 1).split(",")
	DirAccess.make_dir_recursive_absolute(dir)
	A768 = load("res://scripts/level/a768/a768.gd")
	root.size = Vector2i(W, H)
	w = Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	cam = Camera3D.new(); w.add_child(cam); cam.current = true; cam.near = 0.02; cam.far = 3000.0
	for what in ["jets", "angry"]: if what in todo: await _jets(what)
	if "board" in todo: await _board()
	if "smoke" in todo: await _smoke()
	if "beam" in todo: await _beam()
	var j := FileAccess.open(dir + "/films.json", FileAccess.WRITE); j.store_string(JSON.stringify(films)); j.close()
	print("[a768] done")
	quit()

func _set_state(s: Array) -> void:
	root.get_node("Game").reduce_flash = s[1]; A768.ON = s[2]

func _jets(what: String) -> void:
	W = 160; H = 130; root.size = Vector2i(W, H)
	for l in w.find_children("*", "Light3D", true, false): (l as Light3D).shadow_enabled = false
	for s in STATES:
		_set_state(s); seed(768)
		var d: Node3D = load("res://scripts/cutscene/drone_actor.gd").new(); w.add_child(d)
		d.hover = 1.0; d.t = 0.0; d.rotation.y = 0.5
		d.emote("angry" if what == "angry" else "neutral", 99.0)
		var body := d.model.get_node_or_null("DodgerBody") as Node3D
		if body: body.visible = false      # only the flames: his shell takes seconds a frame to draw on a processor
		for i in 40: await process_frame
		# the camera rides with him, one flame fills the picture, in front of something dark (where a flicker shows most)
		var back := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(3, 3); back.mesh = q
		var bm := StandardMaterial3D.new(); bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bm.albedo_color = Color(0.12, 0.12, 0.14); back.material_override = bm
		d.model.add_child(back); back.position = Vector3(0.45, -0.38, -0.4)
		cam.reparent(d.model); cam.position = Vector3(0.452, -0.36, 0.5); cam.rotation = Vector3.ZERO; cam.fov = 30.0; cam.reset_physics_interpolation()
		await _film(what, s[0], 75, Callable())
		cam.reparent(w)
		d.queue_free(); await process_frame
	W = 320; H = 260; root.size = Vector2i(W, H)

## one far tower's billboard, filled into the picture; its share runs 0 -> 1 as atmos508 writes it (a step every quarter second over 2.5 s)
func _board() -> void:
	var m: ShaderMaterial = load("res://scripts/level/docks/skyline_look.gd").material(0)
	m.set_shader_parameter("per_tower", true); m.set_shader_parameter("bb_cut", true)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
	var cy := CylinderMesh.new(); cy.top_radius = 1.0; cy.bottom_radius = 1.0; cy.height = 1.0; cy.radial_segments = 24
	mm.mesh = cy; mm.instance_count = 1; mm.set_instance_color(0, Color(0.8, 0.8, 0.82))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; w.add_child(mi)
	var at := Vector3.ZERO
	for k in 20:      # the shader's own seed decides which towers carry a board: the first whose picture changes with the boards off
		at = Vector3(200.0 + k * 3.0, 0, 20.0)
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(14, 90, 14)), at))
		var mid := at + Vector3(0, 45.0 - 15.5, 0)
		_look(mid - Vector3(at.x, 0, at.z).normalized() * 60.0, mid, 20.0)
		var got: Array = []
		for on in [true, false]:
			m.set_shader_parameter("billboards", on)
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			got.append(root.get_texture().get_image().get_pixel(W / 2, H / 2))
		m.set_shader_parameter("billboards", true)
		if absf(got[0].r - got[1].r) + absf(got[0].g - got[1].g) + absf(got[0].b - got[1].b) > 0.15: print("[a768] board at ", at); break
	for s in STATES:
		_set_state(s)
		m.set_shader_parameter("bb_still", A768.still())
		await _film("board", s[0], 180, func(t: float) -> void:
			var g := clampf(floorf(t / 0.25) * 0.1, 0.0, 1.0)
			mm.set_instance_custom_data(0, Color(g * 0.7, g, 0, 0)))
	mi.queue_free(); await process_frame

func _smoke() -> void:
	var L := Node3D.new(); w.add_child(L)
	var fv := FogVolume.new(); fv.size = Vector3(10, 30, 10); L.add_child(fv)
	var src := ShaderMaterial.new(); src.shader = load("res://shaders/smoke_column.gdshader")
	var nt := load("res://scripts/level/layout/chaos.gd")._noise_tex3d() as NoiseTexture3D
	if nt.get_data().is_empty(): await nt.changed
	src.set_shader_parameter("noise_tex", nt); src.set_shader_parameter("lean", 0.18); fv.material = src
	var n: Node = load("res://scripts/level/g650/g650.gd").new(); n.fv = fv; fv.add_child(n)
	fv.global_position = Vector3(0, 13, 0)
	_look(Vector3(0, 8, 32), Vector3(0, 12, 0), 50.0)
	for i in 20: await process_frame
	_set_state(STATES[2])
	await _film("smoke", "reduced", 150, Callable())
	L.queue_free(); await process_frame

## one searchlight at full strength, swept as fast as atmos510 ever does (55 degrees either side, 16 s a swing), with and without
func _beam() -> void:
	var A = load("res://scripts/level/atmos510/atmos510.gd")
	var cone := CylinderMesh.new(); cone.top_radius = 1.0; cone.bottom_radius = 0.03; cone.radial_segments = 14; cone.height = 1.0; cone.rings = 1; cone.cap_top = false; cone.cap_bottom = false
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = cone; mm.instance_count = 1
	var sh := Shader.new(); sh.code = A.CODE
	var m := ShaderMaterial.new(); m.shader = sh
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.extra_cull_margin = 520.0; w.add_child(mi)
	mm.set_instance_custom_data(0, Color(1, 0, 0, 0))
	_look(Vector3.ZERO, Vector3(300, 110, 0), 70.0)
	_set_state(STATES[2])
	await _film("beam", "reduced", 150, func(t: float) -> void:
		var az := deg_to_rad(55.0) * sin(TAU * t / 16.0)
		var el := deg_to_rad(50.0)
		var d := Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az))
		var u := d.cross(Vector3.UP).normalized()
		mm.set_instance_transform(0, Transform3D(Basis(u * A.TIP_R, d * A.LEN, d.cross(u) * A.TIP_R), Vector3(300, 50, 0) + d * (A.LEN * 0.5))))
	mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
	await _film("beam", "off", 2, Callable())
	mi.queue_free()
