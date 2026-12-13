extends SceneTree
## spec346 Forward+ sparkle bench (test tool), without the level (the full level doesn't run on software Vulkan).
##   VK... xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 \
##     -s res://scripts/level/spec346/spec346_bench.gd -- --dump=/tmp/sp/dump --out=/tmp/sp/b0 [--only=a,b] [--aa=taa|off|fxaa|msaa2]
##     [--dist=a,b,c] [--warm=8] [--frames=16] [--pan=0.25] [--lim=amount,limit] [--no-spec346]
## Items: the glossy level materials from `--spec346-dump` (spec346_probe.gd, level run) plus Vesk, a washer, Dodger,
## the Crane Bot and a roller. Each sits at the origin with the level's sky and sun; the camera looks toward the sun
## from each distance and pans slowly (--pan pixels a frame). Frames go to <out>/<item>_<dist>_<n>.png plus an
## object-hidden frame (<item>_<dist>_bg.png); spec346_flicker.py turns them into frame-to-frame change.
var args := OS.get_cmdline_user_args()
var dump := "/tmp/sp/dump"
var out := "/tmp/sp/bench"
var jobs := []          # [name, Callable maker, distances, elevation deg, size]
var job := -1
var dist_i := 0
var t := 0
var warm := 8
var frames := 16
var pan := 0.25
var root3: Node3D
var cam: Camera3D
var cur: Node3D
var target := Vector3.ZERO
var yaw0 := 0.0
var D := 10.0
var elev := 15.0
var phase := 0     # 0 settle, 1 bg frame, 2 warm+frames

func _a(k: String, d := "") -> String:
	for a in args:
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
		if a == k: return "1"
	return d

func _initialize() -> void:
	dump = _a("--dump", dump); out = _a("--out", out)
	warm = int(_a("--warm", "8")); frames = int(_a("--frames", "16")); pan = float(_a("--pan", "0.25"))
	DirAccess.make_dir_recursive_absolute(out)
	root3 = Node3D.new(); root.add_child(root3)
	var we := WorldEnvironment.new()
	we.environment = load(dump + "/env.res") if FileAccess.file_exists(dump + "/env.res") else Environment.new()
	root3.add_child(we)
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	for l in FileAccess.get_file_as_string(dump + "/list.tsv").split("\n"):
		var c := l.split("\t")
		if c.size() >= 4 and c[0] == "sun":
			sun.basis = str_to_var(c[1]); sun.light_color = str_to_var(c[2]); sun.light_energy = float(c[3])
	root3.add_child(sun)
	if _a("--matte") != "":       # reference: no sun highlight and no sky reflection (what's left is edges moving)
		sun.light_specular = 0.0
		we.environment = we.environment.duplicate(); we.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	cam = Camera3D.new(); cam.fov = 70.0; cam.far = 600.0; root3.add_child(cam); cam.current = true
	var vp := root
	match _a("--aa", "taa"):
		"taa": vp.use_taa = true; vp.msaa_3d = Viewport.MSAA_DISABLED; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		"off": vp.use_taa = false; vp.msaa_3d = Viewport.MSAA_DISABLED; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		"fxaa": vp.use_taa = false; vp.msaa_3d = Viewport.MSAA_DISABLED; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		"msaa2": vp.use_taa = false; vp.msaa_3d = Viewport.MSAA_2X; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	if _a("--lim") != "":
		var p := _a("--lim").split(",")
		RenderingServer.screen_space_roughness_limiter_set_active(true, float(p[0]), float(p[1]))
	var dists := Array(_a("--dist", "8,25,60").split(",")).map(func(x): return float(x))
	var only := _a("--only").split(",", false)
	for l in FileAccess.get_file_as_string(dump + "/list.tsv").split("\n"):
		var c := l.split("\t")
		if c.size() < 3 or c[2] != "true" or c[0] == "vesk": continue
		var file: String = dump + "/" + (("%s_%s.scn" % [c[0], c[1]]) if c[0].is_valid_int() else c[0] + ".scn")
		var nm: String = (c[0] + "_" + c[1]) if c[0].is_valid_int() else c[0]
		var big := c[1] in ["ground", "ground_wet", "arenafloor_ground", "painted_steel", "steel_gloss", "garden_surface"]
		var small := c[1] in ["vesk", "washer"] or (c.size() > 5 and _small(c[5]))
		jobs.append([nm, func(): return (load(file) as PackedScene).instantiate(), dists.map(func(x): return x * 0.4) if small else dists, 22.0 if big else 12.0])
	jobs.append(["vesk", func():
		var h: Node3D = load(load("res://scripts/hero_pick.gd").model()).instantiate(); h.scale = Vector3.ONE * 0.9
		var w := Node3D.new(); w.add_child(h); w.set_meta("hero", h); return w, dists.map(func(x): return x * 0.4), 10.0])
	jobs.append(["dodger", func(): return load("res://scripts/cutscene/drone_actor.gd").new(), dists.map(func(x): return x * 0.4), 10.0])
	jobs.append(["roller", func(): return load("res://scripts/enemy_roller.gd").new(), dists.map(func(x): return x * 0.4), 10.0])
	jobs.append(["crane", func(): return load("res://scripts/cranebot.gd").new(), dists.map(func(x): return x * 2.0), 14.0])
	if _a("--walls") != "":      # `--walls`: each glossy shader on a 12 x 4 m container-sized wall (wide surface, no hollow aabb)
		jobs = []
		for l in FileAccess.get_file_as_string(dump + "/list.tsv").split("\n"):
			var c := l.split("\t")
			if c.size() < 3 or not c[0].is_valid_int() or not (c[1] in ["painted_steel", "kitbash", "worn_surface", "garden_surface", "std"]): continue
			if c[1] == "std" and not (int(c[0]) in [0, 2, 5]): continue
			if jobs.any(func(j): return j[0].begins_with("wall_" + c[1]) and c[1] != "std"): continue
			var file: String = dump + "/%s_%s.scn" % [c[0], c[1]]
			jobs.append(["wall_%s_%s" % [c[1], c[0]], func():
				var src: Node = (load(file) as PackedScene).instantiate()
				var mi: MeshInstance3D = src if src is MeshInstance3D else src.find_children("*", "MeshInstance3D", true, false)[0]
				var w := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(12, 4, 2.4); w.mesh = bm
				w.material_override = mi.get_active_material(0); w.position.y = 2.0; src.free()
				if w.material_override is ShaderMaterial and (w.material_override as ShaderMaterial).shader.code.contains("uniform vec3 box_half"):
					w.set_instance_shader_parameter("box_half", Vector3(6, 2, 1.2))
				var h := Node3D.new(); h.add_child(w); h.set_meta("face", true); return h, dists, 8.0])
	if only.size(): jobs = jobs.filter(func(j): return only.has(j[0]) or only.has(j[0].get_slice("_", 0)))
	print("[bench] %d items" % jobs.size())
	_next.call_deferred()

## floors: the ground layer arrays are built at run time (ground.gd) and don't survive the dump: rebuild them
var _gr: Node = null
func _fix_tex(n: Node) -> void:
	for m in n.find_children("*", "GeometryInstance3D", true, false) + ([n] if n is GeometryInstance3D else []):
		var g := m as GeometryInstance3D
		var mats := [g.material_override]
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			for s in (g as MeshInstance3D).mesh.get_surface_count(): mats.append((g as MeshInstance3D).get_active_material(s))
		for mat in mats:
			if not (mat is ShaderMaterial) or (mat as ShaderMaterial).get_shader_parameter("nrm") == null and not (mat as ShaderMaterial).shader.code.contains("sampler2DArray nrm"): continue
			if _gr == null:
				_gr = load("res://scripts/level/ground/ground.gd").new(); _gr.set("_m104", false); _gr._make_arrays()
			mat.set_shader_parameter("alb", _gr.alb_arr); mat.set_shader_parameter("nrm", _gr.nrm_arr); mat.set_shader_parameter("macro", _gr.macro)

func _small(size_s: String) -> bool:
	var v = str_to_var("Vector3" + size_s) if size_s.begins_with("(") else null
	return v is Vector3 and maxf(v.x, maxf(v.y, v.z)) < 1.5

func _next() -> void:
	if cur: cur.queue_free(); cur = null
	job += 1; dist_i = 0
	if job >= jobs.size(): print("[bench] done"); quit(); return
	cur = jobs[job][1].call(); root3.add_child(cur)
	_fix_tex(cur)
	if _a("--fix") != "": print("[bench] spec346 ", preload("res://scripts/level/spec346/spec346.gd").patch_all(cur), " failed ", preload("res://scripts/level/spec346/spec346.gd").failed)
	if cur.has_meta("hero"): preload("res://scripts/chars/hero_dome_fx.gd").attach(cur.get_meta("hero"))
	if jobs[job][0] == "crane":
		cur.visible = true
		for k in ["magnet"]: if cur.get(k): cur.get(k).visible = true
	_start()

func _start() -> void:
	D = jobs[job][2][dist_i]; elev = jobs[job][3]
	var ab := _aabb(cur)
	target = ab.get_center()
	if ab.size.y < 2.0 and ab.size.x > 6.0: target.y = ab.end.y      # floors: look at the top
	phase = 0; t = 0

func _aabb(n: Node) -> AABB:
	var a := AABB(); var first := true
	for m in n.find_children("*", "VisualInstance3D", true, false) + ([n] if n is VisualInstance3D else []):
		var v := m as VisualInstance3D
		var b := v.global_transform * v.get_aabb()
		if first: a = b; first = false
		else: a = a.merge(b)
	return a

## toward the sun: the sun shines along its -Z, so the camera sits down-light of the item and looks back up-light
func _place(yaw_off: float) -> void:
	var toward := Vector3(-0.5, 0.0, -0.75).normalized()      # (horizontal, filled from the sun at start)
	var sunl := root3.find_children("*", "DirectionalLight3D", true, false)
	if sunl.size(): var z: Vector3 = (sunl[0] as Node3D).global_basis.z; toward = Vector3(z.x, 0, z.z).normalized()
	var back := -toward.rotated(Vector3.UP, deg_to_rad(25.0))   # a little off the sun line (no flat-out sun in frame)
	if cur and cur.has_meta("face"):
		# walls: the camera on the sun's side, 70 deg round, and the wall turned to the half-way direction, so the sun's
		# highlight lands on the face (where a glint sparkles), not on a face turned away
		back = toward.rotated(Vector3.UP, deg_to_rad(70.0))
		var hv := (toward + back).normalized()
		cur.rotation.y = atan2(hv.x, hv.z)
	var e := deg_to_rad(elev)
	var pos := target + (back * cos(e) + Vector3.UP * sin(e)) * D
	var b := Basis.looking_at(target - pos)
	cam.transform = Transform3D(b.rotated(Vector3.UP, yaw_off), pos)

func _process(_dt: float) -> bool:
	if job >= jobs.size() or cur == null: return false
	t += 1
	var deg_px := cam.fov / float(root.get_visible_rect().size.y)
	var name := "%s_%02d" % [jobs[job][0], int(D)]
	if phase == 0:
		cur.visible = false; _place(0.0)
		if t >= 4: phase = 1; t = 0
	elif phase == 1:
		if t == 1:
			cur.process_mode = Node.PROCESS_MODE_DISABLED      # bobbing/rolling/idle animation would read as flicker
			for ap in cur.find_children("*", "AnimationPlayer", true, false): (ap as AnimationPlayer).pause()
		if t == 6: root.get_texture().get_image().save_png("%s/%s_bg.png" % [out, name])
		if t >= 6: cur.visible = true; phase = 2; t = 0
	else:
		_place(deg_to_rad(deg_px * pan * t))
		if t > warm: root.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, name, t - warm])
		if t >= warm + frames:
			dist_i += 1
			if dist_i >= jobs[job][2].size(): _next()
			else: _start()
	return false
