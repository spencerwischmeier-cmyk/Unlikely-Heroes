extends SceneTree
## refl378 reflections bench (test tool): Forward+ on software Vulkan without the level (the full level runs out of
## memory on lavapipe). Built from a level dump (`--spec346-dump=<dir>`: materials, env, sun) like ssfx372's bench.
## Three places: OPEN (sky all round), DECK (under an 8 x 8 m deck on posts, open sides) and SHED (3 walls + roof, open
## to the camera). Each holds the same row, left to right: a diffuse grey reference block, painted steel, glossy steel,
## chrome (metal 1, rough 0.22), brushed metal (metal 0.85, rough 0.5) and a glass pane (Mats.glass) in front of a
## dark backing board. Samples lean back `--tilt` degrees (40) so they mirror what is above them. Per shot it writes <out>/<place>.png and <out>/<place>.json (screen rect of each sample), so
## Q = (sample in cover / sample in open) / (reference in cover / reference in open) says whether a metal is lit like
## the place it is in (1) or still mirrors the open sky (> 1). Run with `--fixed-fps 60`, TAA on, MSAA off:
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 640x360 \
##     --fixed-fps 60 -s res://scripts/level/refl378/refl378_bench.gd -- --dump=/tmp/ss/dump --out=/tmp/rf/base [opts]
## Options: --env=prop:val,...  --probe=deck,shed (adds refl378's probes there)  --only=open,deck,shed  --warm=n
var args := OS.get_cmdline_user_args()
var dump := "/tmp/ss/dump"
var out := "/tmp/rf/bench"
var warm := 60
var root3: Node3D
var cam: Camera3D
var env: Environment
var places := {"open": Vector3(-24, 0, 0), "deck": Vector3(0, 0, 0), "shed": Vector3(24, 0, 0)}
var samples := []      # [place, name, node]
var shots := []
var si := -1
var f := 0
var _gr: Node = null
const NAMES := ["ref", "painted", "gloss", "chrome", "brushed", "glass"]

func _a(k: String, d := "") -> String:
	for a in args:
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
		if a == k: return "1"
	return d

func _initialize() -> void:
	dump = _a("--dump", dump); out = _a("--out", out); warm = int(_a("--warm", str(warm)))
	DirAccess.make_dir_recursive_absolute(out)
	root3 = Node3D.new(); root.add_child(root3)
	var we := WorldEnvironment.new()
	env = (load(dump + "/env.res") as Environment).duplicate(true)
	env.ssao_enabled = true; env.ssil_enabled = true; env.sdfgi_enabled = true; env.volumetric_fog_enabled = true; env.glow_enabled = true
	env.ssr_enabled = false
	for kv in _a("--env").split(",", false):
		var p := kv.split(":")
		var cur = env.get(p[0])
		env.set(p[0], (p[1] == "1" or p[1] == "true") if cur is bool else float(p[1]))
	we.environment = env; root3.add_child(we)
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_normal_bias = 1.2; sun.shadow_blur = 1.5
	for l in FileAccess.get_file_as_string(dump + "/list.tsv").split("\n"):
		var c := l.split("\t")
		if c.size() >= 4 and c[0] == "sun":
			sun.basis = str_to_var(c[1]); sun.light_color = str_to_var(c[2]); sun.light_energy = float(c[3])
	root3.add_child(sun)
	var RS := RenderingServer
	RS.environment_set_ssao_quality(RS.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50.0, 300.0)
	RS.environment_set_ssil_quality(RS.ENV_SSIL_QUALITY_HIGH, true, 0.5, 4, 50.0, 300.0)
	RS.environment_set_sdfgi_ray_count(RS.ENV_SDFGI_RAY_COUNT_32)
	root.use_taa = _a("--taa", "1") == "1"; root.msaa_3d = Viewport.MSAA_DISABLED
	_stage()
	cam = Camera3D.new(); cam.fov = 60.0; cam.far = 900.0; root3.add_child(cam); cam.current = true
	var only := _a("--only").split(",", false)
	for k in places:
		if only.is_empty() or only.has(k): shots.append(k)
	print("[refl378-bench] sdfgi %s ssr %s probes %s shots %s" % [env.sdfgi_enabled, env.ssr_enabled, _a("--probe"), shots])
	_next()

func _mat_of(file: String) -> Material:
	var src: Node = (load(file) as PackedScene).instantiate()
	var mi: MeshInstance3D = src if src is MeshInstance3D else src.find_children("*", "MeshInstance3D", true, false)[0]
	var m := mi.get_active_material(0)
	src.free()
	return m

func _stage() -> void:
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 60)
	fl.mesh = pm; fl.material_override = _mat_of(dump + "/12_ground.scn"); root3.add_child(fl)
	_fix_tex(fl.material_override)
	var steel := _mat_of(dump + "/16_painted_steel.scn")
	var gloss := _mat_of(dump + "/18_steel_gloss.scn")
	var kb := _mat_of(dump + "/20_kitbash.scn")
	var M := preload("res://scripts/mats.gd")
	var refm := M.std(Color(0.5, 0.5, 0.5), 0.0, 0.85)
	var mats := [refm, steel, gloss, M.std(Color(0.9, 0.9, 0.92), 1.0, 0.22), M.std(Color(0.75, 0.73, 0.7), 0.85, 0.5), M.glass()]
	var dark := M.std(Color(0.08, 0.08, 0.09), 0.0, 0.9)
	# DECK: 8 x 8 m at 3.2 m on 4 posts
	var d: Vector3 = places.deck
	_box(d + Vector3(0, 3.4, 0), Vector3(8, 0.4, 8), steel)
	for x in [-3.7, 3.7]: for z in [-3.7, 3.7]: _box(d + Vector3(x, 1.6, z), Vector3(0.35, 3.2, 0.35), steel)
	# SHED: back + side walls and a roof, open toward +z (the camera)
	var s: Vector3 = places.shed
	_box(s + Vector3(0, 3.4, 0), Vector3(8.4, 0.4, 8.4), kb)
	_box(s + Vector3(0, 1.6, -4.0), Vector3(8.4, 3.2, 0.4), kb)
	for x in [-4.0, 4.0]: _box(s + Vector3(x, 1.6, 0), Vector3(0.4, 3.2, 8.4), kb)
	for k in places:
		var c: Vector3 = places[k]
		for i in NAMES.size():
			var p: Vector3 = c + Vector3(-3.0 + i * 1.2, 0.0, -1.0)
			if NAMES[i] == "glass": _box(p + Vector3(0, 0.75, -0.25), Vector3(0.9, 1.5, 0.1), dark)
			var mi := _box(p + Vector3(0, 0.75, 0), Vector3(0.9, 1.5, 0.12 if NAMES[i] == "glass" else 0.4), mats[i])
			# tilted back so the camera sees what is ABOVE the sample in it (the roof, or the sky in the open)
			mi.rotation.x = -deg_to_rad(float(_a("--tilt", "40")))
			samples.append([k, NAMES[i], mi])
	for k in _a("--probe").split(",", false):
		preload("res://scripts/level/refl378/refl378.gd").bench_probe(root3, places[k], k)

func _box(p: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = m; mi.position = p
	root3.add_child(mi)
	if m is ShaderMaterial and (m as ShaderMaterial).shader.code.contains("uniform vec3 box_half"): mi.set_instance_shader_parameter("box_half", s * 0.5)
	return mi

func _fix_tex(mat) -> void:
	if not (mat is ShaderMaterial): return
	if _gr == null:
		_gr = load("res://scripts/level/ground/ground.gd").new(); _gr.set("_m104", false); _gr._make_arrays()
	mat.set_shader_parameter("alb", _gr.alb_arr); mat.set_shader_parameter("nrm", _gr.nrm_arr); mat.set_shader_parameter("macro", _gr.macro)

func _next() -> void:
	si += 1; f = 0
	if si >= shots.size(): print("[refl378-bench] done"); quit(); return
	var c: Vector3 = places[shots[si]]
	cam.look_at_from_position(c + Vector3(0, 1.3, 5.2), c + Vector3(0, 0.9, -1.0), Vector3.UP)

func _process(_dt: float) -> bool:
	if si < 0 or si >= shots.size(): return false
	f += 1
	if f == warm:
		RenderingServer.frame_post_draw.connect(_save.bind(shots[si]), CONNECT_ONE_SHOT)
	return false

func _save(place: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, place])
	var rects := {}
	for s in samples:
		if s[0] != place: continue
		var mi: MeshInstance3D = s[2]
		# the front face's middle 60%
		var c := mi.global_transform * Vector3(0, 0, (mi.mesh as BoxMesh).size.z * 0.5)
		var a := cam.unproject_position(mi.global_transform * Vector3(-0.27, 0.45, (mi.mesh as BoxMesh).size.z * 0.5)); var b := cam.unproject_position(mi.global_transform * Vector3(0.27, -0.45, (mi.mesh as BoxMesh).size.z * 0.5))
		var vs := root.get_visible_rect().size
		rects[s[1]] = [a.x / vs.x, a.y / vs.y, b.x / vs.x, b.y / vs.y]     # fractions of the frame
	var fo := FileAccess.open("%s/%s.json" % [out, place], FileAccess.WRITE); fo.store_string(JSON.stringify(rects)); fo.close()
	_next()
