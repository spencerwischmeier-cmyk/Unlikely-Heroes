extends SceneTree
## ssfx372 screen-space effects bench (test tool), Forward+ on software Vulkan, without the level (the full level runs out
## of memory on lavapipe). A small stage built from the level's own dumped materials, sky, sun and environment
## (`--spec346-dump=<dir>` in a level run), with the Junkyard mood on top (the area with SSR on and the strongest AO
## next to the arena), and pc126's PC render quality:
##   floor: the Junkyard's wet ground; a 8 x 8 m painted-steel deck on posts at 3.2 m; a kitbash wall 16 m back; Vesk;
##   a dark ball that crosses in front of the wall at 8 m/s (TAA trails).
## Shots (camera spots): halo (Vesk against the wall and sky), deck (under the deck: AO/SSIL/SDFGI), ssr (down the wet
## floor to the wall, the wall at the screen edge), fog (toward the sun past the posts), taa (the ball crossing).
## Each shot warms `--warm` frames, then saves `--frames` frames to <out>/<shot>_<n>.png. Run with `--fixed-fps 60`:
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 640x360 --fixed-fps 60 \
##     -s res://scripts/level/ssfx372/ssfx372_bench.gd -- --dump=/tmp/ss/dump --out=/tmp/ss/base [options]
## Options: --only=halo,deck  --hide=vesk|ball  --taa=0  --env=prop:value,...  (any Environment float/bool)
##   --ssaoq=q,half,adapt,blur,fs,fe  --ssilq=...  --rays=n (enum index: 3 = 32 rays)  --vfog=size,depth[,filter]
##   --msaa=0 (keep TAA, drop pc126's 2x MSAA: on lavapipe the MSAA normal/roughness resolve comes out empty, so AO,
##   SSIL, most SDFGI and half of SSR vanish under MSAA; measure with --msaa=0)  --vesk-run=m/s (Vesk crosses in the taa shot)
## Shot "pan": the camera slides sideways at 1.5 m/s past the deck (AO crawl, fog shaft pop); use --frames=12.
var args := OS.get_cmdline_user_args()
var dump := "/tmp/ss/dump"
var out := "/tmp/ss/bench"
var warm := 40
var frames := 6
var root3: Node3D
var cam: Camera3D
var env: Environment
var vesk: Node3D
var ball: MeshInstance3D
var shots := []      # [name, eye, look]
var si := -1
var f := 0
var _gr: Node = null

func _a(k: String, d := "") -> String:
	for a in args:
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
		if a == k: return "1"
	return d

func _initialize() -> void:
	dump = _a("--dump", dump); out = _a("--out", out)
	warm = int(_a("--warm", "40")); frames = int(_a("--frames", "6"))
	DirAccess.make_dir_recursive_absolute(out)
	root3 = Node3D.new(); root.add_child(root3)
	var we := WorldEnvironment.new()
	env = (load(dump + "/env.res") as Environment).duplicate(true)
	# main.gd's PC look (a headless dump may carry the lite tier's switches)
	env.ssao_enabled = true; env.ssil_enabled = true; env.sdfgi_enabled = true; env.volumetric_fog_enabled = true; env.glow_enabled = true
	# the Junkyard mood (area_mood.gd MOODS.junkyard; that script needs the game's autoloads, so its values are copied here)
	var mood := { "tonemap_exposure": 0.8, "adjustment_contrast": 1.18, "adjustment_saturation": 1.12, "volumetric_fog_density": 0.0034,
		"volumetric_fog_albedo": Color(1.0, 0.85, 0.72), "volumetric_fog_anisotropy": 0.78, "fog_light_color": Color(0.95, 0.7, 0.5),
		"fog_sun_scatter": 0.35, "ssao_intensity": 2.8, "ssil_intensity": 1.3, "glow_intensity": 1.0, "glow_bloom": 0.16 }
	for p in mood: env.set(p, mood[p])
	env.ssr_enabled = true; env.ssr_max_steps = 48; env.ssr_fade_in = 0.15; env.ssr_fade_out = 2.0; env.ssr_depth_tolerance = 0.3
	we.environment = env; root3.add_child(we)
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_normal_bias = 1.2; sun.shadow_blur = 1.5; sun.light_volumetric_fog_energy = 1.4
	for l in FileAccess.get_file_as_string(dump + "/list.tsv").split("\n"):
		var c := l.split("\t")
		if c.size() >= 4 and c[0] == "sun":
			sun.basis = str_to_var(c[1]); sun.light_color = str_to_var(c[2]); sun.light_energy = float(c[3])
			sun.directional_shadow_max_distance = float(c[4]) if c.size() > 4 else 160.0
	root3.add_child(sun)
	# pc126 (PC render quality)
	var RS := RenderingServer
	RS.environment_set_ssao_quality(RS.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50.0, 300.0)
	RS.environment_set_ssil_quality(RS.ENV_SSIL_QUALITY_HIGH, true, 0.5, 4, 50.0, 300.0)
	RS.environment_set_sdfgi_ray_count(RS.ENV_SDFGI_RAY_COUNT_32)
	RS.environment_set_volumetric_fog_volume_size(80, 80)
	var vp := root
	vp.use_taa = _a("--taa", "1") == "1"
	vp.msaa_3d = Viewport.MSAA_2X if vp.use_taa else Viewport.MSAA_DISABLED
	if _a("--msaa") != "": vp.msaa_3d = int(_a("--msaa")) as Viewport.MSAA
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.texture_mipmap_bias = -0.5 if vp.use_taa else 0.0
	_overrides()
	_stage()
	cam = Camera3D.new(); cam.fov = 70.0; cam.far = 900.0; root3.add_child(cam); cam.current = true
	var sd: Vector3 = sun.global_basis.z       # toward the sun (a light shines along -z)
	shots = [
		["halo", Vector3(0.9, 0.55, 3.6), Vector3(0.0, 2.6, -16.0)],
		["deck", Vector3(1.5, 1.5, 9.5), Vector3(8.0, 0.9, 0.0)],
		["ssr", Vector3(-4.5, 1.0, 9.0), Vector3(2.0, 0.2, -10.0)],
		["fog", Vector3(8.0, 1.4, 0.0) + Vector3(sd.x, 0, sd.z).normalized() * 9.0, Vector3(8.0, 2.6, 0.0) - Vector3(sd.x, 0, sd.z).normalized() * 6.0],
		["taa", Vector3(0.9, 1.4, 6.0), Vector3(0.0, 1.4, -16.0)],
		["pan", Vector3(0.5, 1.6, 8.5), Vector3(7.0, 1.2, -1.0)],     # camera slides sideways at 1.5 m/s (AO crawl, shaft pop)
	]
	var only := _a("--only").split(",", false)
	if only.size(): shots = shots.filter(func(s): return only.has(s[0]))
	print("[ssfx372-bench] env ssao r %.2f i %.2f ssil i %.2f sdfgi %s vfog %.4f ssr %s taa %s shots %d" % [env.ssao_radius, env.ssao_intensity, env.ssil_intensity, env.sdfgi_enabled, env.volumetric_fog_density, env.ssr_enabled, vp.use_taa, shots.size()])
	_next()

func _overrides() -> void:
	var RS := RenderingServer
	for kv in _a("--env").split(",", false):
		var p := kv.split(":")
		var cur = env.get(p[0])
		env.set(p[0], (p[1] == "1" or p[1] == "true") if cur is bool else float(p[1]))
	var q := _a("--ssaoq").split(",", false)
	if q.size() == 6: RS.environment_set_ssao_quality(int(q[0]), q[1] == "1", float(q[2]), int(q[3]), float(q[4]), float(q[5]))
	q = _a("--ssilq").split(",", false)
	if q.size() == 6: RS.environment_set_ssil_quality(int(q[0]), q[1] == "1", float(q[2]), int(q[3]), float(q[4]), float(q[5]))
	if _a("--rays") != "": RS.environment_set_sdfgi_ray_count(int(_a("--rays")))
	q = _a("--vfog").split(",", false)
	if q.size() >= 2: RS.environment_set_volumetric_fog_volume_size(int(q[0]), int(q[1]))
	if q.size() >= 3: RS.environment_set_volumetric_fog_filter_active(q[2] == "1")

func _mat_of(file: String) -> Material:
	var src: Node = (load(file) as PackedScene).instantiate()
	var mi: MeshInstance3D = src if src is MeshInstance3D else src.find_children("*", "MeshInstance3D", true, false)[0]
	var m := mi.get_active_material(0)
	src.free()
	return m

func _stage() -> void:
	# floor: the Junkyard's wet ground (its layer arrays are built at run time: rebuild them)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); pm.subdivide_width = 8; pm.subdivide_depth = 8
	fl.mesh = pm; fl.material_override = _mat_of(dump + "/15_ground_wet.scn"); root3.add_child(fl)
	_fix_tex(fl.material_override)
	var steel := _mat_of(dump + "/16_painted_steel.scn")
	var kb := _mat_of(dump + "/20_kitbash.scn")
	_box(Vector3(8, 3.4, 0), Vector3(8, 0.4, 8), steel)
	for x in [4.3, 11.7]: for z in [-3.7, 3.7]: _box(Vector3(x, 1.6, z), Vector3(0.35, 3.2, 0.35), steel)
	_box(Vector3(0, 2.5, -16), Vector3(16, 5, 2.4), kb)
	_box(Vector3(-9, 1.0, -6), Vector3(2.4, 2.0, 2.4), kb)     # a crate beside the puddles
	var h: Node3D = load(load("res://scripts/hero_pick.gd").model()).instantiate(); h.scale = Vector3.ONE * 0.9
	vesk = Node3D.new(); vesk.add_child(h); root3.add_child(vesk)
	preload("res://scripts/chars/hero_dome_fx.gd").attach(h)
	ball = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; ball.mesh = sm
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color(0.08, 0.08, 0.09); bm.roughness = 0.6; ball.material_override = bm
	root3.add_child(ball); ball.position = Vector3(-30, 1.4, -4)
	if _a("--hide") == "vesk": vesk.visible = false
	if _a("--hide") == "ball": ball.visible = false

func _box(p: Vector3, s: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = m; mi.position = p
	root3.add_child(mi)
	if m is ShaderMaterial and (m as ShaderMaterial).shader.code.contains("uniform vec3 box_half"): mi.set_instance_shader_parameter("box_half", s * 0.5)

func _fix_tex(mat) -> void:
	if not (mat is ShaderMaterial): return
	if _gr == null:
		_gr = load("res://scripts/level/ground/ground.gd").new(); _gr.set("_m104", false); _gr._make_arrays()
	mat.set_shader_parameter("alb", _gr.alb_arr); mat.set_shader_parameter("nrm", _gr.nrm_arr); mat.set_shader_parameter("macro", _gr.macro)

func _next() -> void:
	si += 1; f = 0
	if si >= shots.size(): print("[ssfx372-bench] done"); quit(); return
	cam.look_at_from_position(shots[si][1], shots[si][2], Vector3.UP)

func _process(dt: float) -> bool:
	if si < 0 or si >= shots.size(): return false
	# the ball crosses at 8 m/s during the taa shot's saved frames (and the last 6 warm frames, so TAA has history)
	if shots[si][0] == "taa":
		var k := f - (warm - 6)
		ball.position.x = -6.0 + 8.0 * dt * maxf(k, 0.0)
		if _a("--vesk-run") != "":   # Vesk crosses at run speed instead (dome glass is transparent: no motion vectors)
			vesk.position.x = -3.0 + float(_a("--vesk-run")) * dt * maxf(k, 0.0)
	if shots[si][0] == "pan":
		var r := Vector3(1, 0, -0.35).normalized() * 1.5 * dt * f
		cam.look_at_from_position(shots[si][1] + r, shots[si][2] + r, Vector3.UP)
	f += 1
	if f > warm and f - warm - 1 < frames:
		var n := f - warm - 1
		RenderingServer.frame_post_draw.connect(_save.bind("%s/%s_%d.png" % [out, shots[si][0], n], n + 1 >= frames), CONNECT_ONE_SHOT)
	return false

func _save(file: String, last: bool) -> void:
	root.get_texture().get_image().save_png(file)
	if last: _next()
