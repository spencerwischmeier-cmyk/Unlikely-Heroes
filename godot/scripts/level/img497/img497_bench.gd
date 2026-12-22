extends SceneTree
## img497 Forward+ bench (test tool, no level; runs on software Vulkan):
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 --fixed-fps 60 \
##     -s res://scripts/level/img497/img497_bench.gd -- --mode=city|birds|litter|rails|mv --out=<dir> [--fix]
## The picture is a 960x540 cut-out of the game's 1080-line view, so a metre is as many pixels wide as in the game.
## city:   atmos496's own houses (balconies, washing lines, fans) 110, 180 and 280 m out, panned a quarter pixel a frame
## birds:  atmos495's far flock at 160 and 280 m, still camera
## litter: air496's leaf and paper sheets on a floor at 6 to 22 m, panned
## rails:  4, 5 and 7 cm railings in the level's own materials (textured metal, look47's steel, the yard's painted steel) at
##         8, 60 and 110 m, panned
## mv:     what TAA is told about movement: one thing moved by a shader, one by its MultiMesh, one by its node
var args := OS.get_cmdline_user_args()
var out := "/tmp/o/b497"
var cam: Camera3D
var world: Node3D
var steps := []          # [name, setup, warm frames, saves, pan px a frame]
var i := 0
var t := 0
var at := Transform3D()
var fix := false
var tick := Callable()
var I = null
var keep := []

func _a(k: String, d := "") -> String:
	for a in args:
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
		if a == k: return "1"
	return d

func _initialize() -> void:
	out = _a("--out", out); fix = _a("--fix") != ""
	DirAccess.make_dir_recursive_absolute(out)
	world = Node3D.new(); root.add_child(world)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.74, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.5
	we.environment = e; world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.basis = Basis(Vector3(-0.8660254, 0, -0.5), Vector3(-0.25, 0.8660254, 0.4330127), Vector3(0.4330127, 0.5, -0.75)).rotated(Vector3.UP, PI)
	sun.light_energy = 1.4; world.add_child(sun)
	cam = Camera3D.new(); cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(35.0)) * 0.5)); cam.far = 900.0
	world.add_child(cam); cam.current = true
	root.use_taa = _a("--aa", "taa") == "taa"; root.msaa_3d = Viewport.MSAA_2X

func _setup() -> void:
	I = load("res://scripts/level/img497/img497.gd")
	match _a("--mode", "city"):
		"city": _city()
		"birds": _birds()
		"litter": _litter()
		"rails": _rails()
		"mv": _mv()

func _city() -> void:
	var A = load("res://scripts/level/atmos496/atmos496.gd").new()
	var Kit = load("res://scripts/level/env361/env361_kit.gd")
	A.set_process(false)
	A._sw = world; A._host = Node3D.new(); A._host.name = "Atmos496"; world.add_child(A._host)
	var houses := []
	var wall: Material = Kit.paint("w497", Color(0.72, 0.6, 0.5), 0.9)
	var bm := BoxMesh.new()
	for j in 6:
		var x := Transform3D(Basis.from_scale(Vector3(7.5, 7.5 + (j % 2), 6.0)), Vector3(25.0 - 24.0 + j * 9.6, 0, -120.0))
		houses.append({xf = x, flat = true, top = x.origin.y + x.basis.y.length() * 0.5})
		var m := MeshInstance3D.new(); m.mesh = bm; m.transform = x; m.material_override = wall; world.add_child(m)
	var B = Kit.CBatch.new()
	A._build_facades(B, houses); A._build_roofs(B, houses)
	B.flush(A._host, false, 0.0)
	for f in A._figs: f.out = 1.0
	for k in A._figs.size(): A._place_fig(k)
	if fix:
		var n = I.new(); keep.append(n); n.sweep(A._host); print("[img497] bench: ", n.stats)
	keep.append(A)
	for d in [110.0, 180.0, 280.0]:
		steps.append(["city_%03d" % d, func(): at = Transform3D(Basis(), Vector3(25, 3.5, -117.0 + d)), 16, 24, 0.25])
	tick = func(f: int):
		if f % 4 == 0:
			for h in A._fans: h.a = fposmod(float(h.a) + float(h.w) / 15.0, TAU)
			A._place_fans()
		if f % 8 == 0: A._place_sheets(f / 60.0)

func _birds() -> void:
	var A = load("res://scripts/level/atmos495/atmos495.gd").new(); keep.append(A)
	var S = load("res://scripts/level/docks/sky.gd")
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = A._bird_mesh()
	mm.instance_count = 11
	var rng := RandomNumberGenerator.new(); rng.seed = 495003
	for k in 11:
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.85, 1.2) * 2.2), Vector3(rng.randf_range(-9, 9), rng.randf_range(-2.5, 2.5), rng.randf_range(-9, 9) - k * 0.8)))
		mm.set_instance_custom_data(k, Color(rng.randf(), rng.randf(), 0, 0))
	var fl := Node3D.new(); fl.name = "Atmos495Flock"; world.add_child(fl)
	var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.material_override = S._shader(S.BIRD); fl.add_child(g)
	if fix:
		var n = I.new(); keep.append(n); n.sweep(fl); print("[img497] bench: ", n.stats)
	for d in [160.0, 280.0]:
		steps.append(["birds_%03d" % d, func(): at = Transform3D(Basis(), Vector3(0, -30, d)).looking_at(Vector3.ZERO), 16, 24, 0.0])
	tick = func(f: int): fl.position.x = f * 2.5 / 60.0; fl.rotation.y = 1.2

func _litter() -> void:
	var A = load("res://scripts/level/air496/air496.gd")
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.55, 0.52, 0.48)
	var pl := PlaneMesh.new(); pl.size = Vector2(60, 60); var f := MeshInstance3D.new(); f.mesh = pl; f.material_override = fm; world.add_child(f)
	var host := Node3D.new(); host.name = "Air496"; world.add_child(host)
	for p in 2:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		mm.mesh = A._sheet(0.3, 0.21, false) if p == 1 else A._sheet(0.2, 0.11, true)
		mm.instance_count = 24
		for k in 24:
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, k * 1.7), Vector3(-1.6 + (k % 4) * 0.9 + p * 0.45, 0.03, -6.0 - (k / 4) * 3.0)))
			mm.set_instance_color(k, (A.PAPER if p == 1 else A.LEAF)[k % 4])
		var g := MultiMeshInstance3D.new(); g.name = "Air496_Paper" if p == 1 else "Air496_Leaves"; g.multimesh = mm; host.add_child(g)
	if fix:
		var n = I.new(); keep.append(n); n.sweep(host); print("[img497] bench: ", n.stats)
	steps.append(["litter", func(): at = Transform3D(Basis(), Vector3(0, 2.2, 0)).looking_at(Vector3(0, 0, -11)), 16, 24, 0.25])

func _rails() -> void:
	var M = load("res://scripts/mats.gd")
	var steel: ShaderMaterial = load("res://scripts/level/yard/arena_look.gd").steel_mat("yellow", true)
	var mats := [M.metal(), load("res://scripts/level/look47/look47_mats.gd").steel("haz"), steel, M.metal(Color(0.6, 0.62, 0.66), true), load("res://scripts/level/env361/env361_kit.gd").CBatch._white(0.75, 0.0)]
	var th := [0.04, 0.07, 0.05, 0.05, 0.05]
	var bm := BoxMesh.new()
	var gs := []
	for j in mats.size():
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = bm; mm.use_colors = j == 4
		var xs := []
		var o := Vector3(-6.0 + (j % 2) * 7.0, 1.5 - (j / 2) * 2.6, 0)
		for h in [0.35, 0.7, 1.05]: xs.append(Transform3D(Basis(Vector3.BACK, 0.03) * Basis.from_scale(Vector3(5.6, th[j], th[j])), o + Vector3(2.8, h, 0)))
		for k in 6: xs.append(Transform3D(Basis.from_scale(Vector3(th[j], 1.2, th[j])), o + Vector3(k * 1.1, 0.6, 0)))
		mm.instance_count = xs.size()
		for k in xs.size():
			mm.set_instance_transform(k, xs[k])
			if j == 4: mm.set_instance_color(k, Color(0.85, 0.6, 0.45))
		var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.material_override = mats[j]; world.add_child(g); gs.append(g)
	if fix:
		var n = I.new(); keep.append(n)
		var i5 = load("res://scripts/level/img495/img495.gd").new(); keep.append(i5)
		i5.other.append_array(gs.slice(0, 4))
		n.rails(i5); n.sweep(gs[4]); print("[img497] bench: ", n.rail_stats)
	for d in [8.0, 60.0, 110.0]:
		steps.append(["rails_%03d" % d, func(): at = Transform3D(Basis(), Vector3(-2.5 if d < 20.0 else 0.0, 0.0 if d < 20.0 else 1.0, d if d > 20.0 else 11.0)), 16, 24, 0.25])

func _mv() -> void:
	root.debug_draw = Viewport.DEBUG_DRAW_MOTION_VECTORS
	var sh := Shader.new(); sh.code = "shader_type spatial;\nvoid vertex() { VERTEX.y += sin(TIME * 12.0) * 3.0; }"
	var cu := Shader.new(); cu.code = "shader_type spatial;\nvoid vertex() { VERTEX.y += INSTANCE_CUSTOM.x; }"
	var no := Shader.new(); no.code = "shader_type spatial;\nvoid vertex() { VERTEX += vec3(0.0); }"
	var b := BoxMesh.new(); b.size = Vector3(1.6, 1.6, 1.6)
	var mk := func(x: float, shd: Shader, interp: bool) -> MultiMesh:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = b; mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D()); mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
		var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.position.x = x
		if not interp: g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if shd: var m := ShaderMaterial.new(); m.shader = shd; g.material_override = m
		world.add_child(g); return mm
	mk.call(-7.0, sh, true)                              # a shader's TIME
	var c: MultiMesh = mk.call(-5.0, cu, true)           # INSTANCE_CUSTOM
	var ds: Array = [mk.call(-3.0, null, true), mk.call(-1.0, null, false), mk.call(1.0, no, true), mk.call(3.0, no, false)]
	var ns := []
	for x in [5.0, 7.0]:
		var n := MeshInstance3D.new(); n.mesh = b; n.position.x = x; world.add_child(n); ns.append(n)
	ns[1].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	steps.append(["mv", func(): at = Transform3D(Basis(), Vector3(0, 0, 22)), 16, 6, 0.0])
	tick = func(f: int):
		var y := sin(f / 60.0 * 12.0) * 3.0
		c.set_instance_custom_data(0, Color(y, 0, 0, 0))
		for d in ds: d.set_instance_transform(0, Transform3D(Basis(), Vector3(0, y, 0)))
		for n in ns: n.position.y = y

var fr := 0
func _process(_dt: float) -> bool:
	if I == null: _setup(); return false
	if i >= steps.size(): print("[img497] bench done"); return true
	var s: Array = steps[i]
	if t == 0: s[1].call()
	fr += 1
	if tick.is_valid(): tick.call(fr)
	cam.transform = at
	var n: int = t - s[2] - 2
	cam.rotate_object_local(Vector3.UP, t * float(s[4]) * deg_to_rad(cam.fov) / root.size.y)
	t += 1
	if n >= 0:
		root.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, s[0], n])
		if n + 1 >= s[3]: i += 1; t = 0
	return false
