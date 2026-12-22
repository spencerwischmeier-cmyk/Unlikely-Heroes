extends SceneTree
## g630 Forward+ shimmer bench (test tool, no level; runs on software Vulkan):
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 64x64 --fixed-fps 60 \
##     -s res://scripts/level/g630/g630_bench.gd -- --out=<dir> [--only=gantry,gate] [--dist=20,45,85] [--fix [--set=min:0/min:1.0, one folder each]] [--frames=12] [--lod=1]
## Each prop is drawn twice a frame while the view pans a quarter pixel: as the game does (TAA, 2x MSAA, mip bias -0.5) in a
## 320x180 cut-out of the 1080-line view, and at four times the size (2x MSAA, no TAA), shrunk: what a perfect picture would show.
## g630_score.py reads the frames: how far off each one is and how much that error jumps about (the shimmer).
const W := 320
const H := 180
var FRAMES := 12
var args := OS.get_cmdline_user_args()
var out := "/tmp/g630/on"
var cams := []
var views := []
var props := []       # [name, node, middle, view direction]
var steps := []
var i := 0
var t := 0
var ready_ := false
var t0 := Time.get_ticks_msec()
var keep := []
var fixer = null
var last := 0
var perfect := {}
var pan := 1.0          # 0 = the camera stands still (g661_bench.gd, which also draws the whole 1080p view: TAA's limits go by the width of the screen)

func _a(k: String, d := "") -> String:
	for a in args:
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
		if a == k: return "1"
	return d

func _initialize() -> void: _setup.call_deferred()

func _setup() -> void:
	out = _a("--out", out); FRAMES = int(_a("--frames", "12")); DirAccess.make_dir_recursive_absolute(out)
	root.disable_3d = true
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	for k in ["sdfgi_enabled", "volumetric_fog_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled", "glow_enabled"]: mn.env.set(k, false)      # slow on a processor, and none of them makes edges
	mn.env.background_mode = Environment.BG_COLOR; mn.env.background_color = Color(0.72, 0.68, 0.6)      # the sky is most of the time here
	mn.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; mn.env.ambient_light_color = Color(0.8, 0.85, 1.0); mn.env.ambient_light_energy = 0.6
	mn.env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	for c in mn.get_children():
		mn.remove_child(c); w.add_child(c)
		if c is Light3D: c.shadow_enabled = false
	keep.append(mn)
	for big in 2:
		var sv := SubViewport.new(); sv.world_3d = root.world_3d; sv.size = Vector2i(W, H) * (4 if big else 1)
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sv.mesh_lod_threshold = float(_a("--lod", "1.0"))
		if big: sv.msaa_3d = Viewport.MSAA_2X; sv.texture_mipmap_bias = 1.0; sv.mesh_lod_threshold = 0.5
		else: sv.use_taa = _a("--aa", "taa") == "taa"; sv.msaa_3d = Viewport.MSAA_2X; sv.texture_mipmap_bias = -0.5
		var c := Camera3D.new(); c.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(35.0)) * H / 1080.0)); c.far = 4000.0
		sv.add_child(c); root.add_child(sv); c.current = true; views.append(sv); cams.append(c)
	var only := _a("--only").split(",", false)
	for p in (_sky() if _a("--sky") != "" else _props()): if only.is_empty() or only.has(p[0]): props.append(p)
	var x := 0.0
	for p in props:
		p[1].position += Vector3(x, 0, 0); p[2] += Vector3(x, 0, 0); x += 400.0; w.add_child(p[1])
		var fl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(60, 1, 60); fl.mesh = bm; fl.position = Vector3(p[2].x, -0.5, 0)
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); fl.material_override = gm; if p.size() <= 4: w.add_child(fl)
		for d in (p[4] if p.size() > 4 else Array(_a("--dist", "20,45,85").split_floats(","))): 
			for v in _a("--set", "as is").split("/"): steps.append([p, d, v])
	load("res://scripts/level/lod511/lod511.gd").settle(0, true)
	if _a("--fix") != "":
		var g = load("res://scripts/level/g630/g630.gd").new(); keep.append(g)
		for p in props: g.sweep(p[1])
		fixer = g
		print("[g630] ", g.stats, " left alone ", g.left)
	ready_ = true; print("[g630] built in %d ms" % (Time.get_ticks_msec() - t0))

func _mesh(m: Mesh, at := Vector3.ZERO, k := 1.0) -> Node3D:
	var n := Node3D.new(); var g := MeshInstance3D.new(); g.mesh = m; g.position = at; g.scale = Vector3.ONE * k; n.add_child(g); return n

## the far view (g631): each piece at the distances it is seen from in the level. The clock stands still, so only the view moves.
func _sky() -> Array:
	Engine.time_scale = 0.0
	var DD = load("res://scripts/level/docks_dressing.gd"); var F = load("res://scripts/level/far586/far586.gd"); var S = load("res://scripts/level/docks/sky.gd")
	var o := []
	var h := Node3D.new(); F.lighthouse(h, Vector3.ZERO); o.append(["house", h, Vector3(0, 98, 0), Vector3(0.6, -0.25, 0.8), [220.0, 330.0]])
	h = Node3D.new(); F.deck(h, Vector3.ZERO, 24.0); DD.place(h, "sky_tower", Vector3(-8, 0, 0), 0.7, 45.0); DD.place(h, "sky_tower", Vector3(9, 0, 4), 2.1, 30.0)
	o.append(["deck", h, Vector3(4, 4, 0), Vector3(0.5, 0.12, 0.8), [130.0, 230.0]])
	h = Node3D.new(); DD.place(h, "island", Vector3.ZERO, 0.4, 24.0); o.append(["islet", h, Vector3(0, 13, 0), Vector3(0.5, 0.1, 0.8), [60.0, 160.0]])
	h = Node3D.new(); DD.place(h, "airship", Vector3.ZERO, 0.4, 8.0); DD.place(h, "freighter", Vector3(14, -6, 0), 1.2, 16.0); o.append(["ships", h, Vector3(6, 2, 0), Vector3(0.5, 0.05, 0.8), [120.0, 240.0]])
	h = Node3D.new(); var B = load("res://scripts/level/flock588/flock588.gd"); var it := []; var rng := RandomNumberGenerator.new(); rng.seed = 31
	for k in 14: it.append([Transform3D(Basis(Vector3.UP, 0.5).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(rng.randf_range(-6, 6), rng.randf_range(-1.5, 1.5), rng.randf_range(-6, 6))), Color.WHITE, Color(rng.randf(), rng.randf(), 0, 0)])
	S._mm(h, B.mesh(), B.material(), it, true); o.append(["birds", h, Vector3.ZERO, Vector3(0.5, -0.25, 0.8), [50.0, 130.0]])
	var WB = load("res://scripts/level/sky/world_beyond.gd"); var cfg: Dictionary = load("res://scripts/level/sky/skyline_cfg.gd").get_cfg("skyharbor")
	for k in cfg.layers.size():      # the painted rings, from their middle
		var wb = WB.new(); wb._add_layer(cfg.layers[k], 96); wb._mats[0].set_shader_parameter("soft", 1.0); wb._mats[0].set_shader_parameter("haze_mix", cfg.layers[k].haze + 0.1); var r: float = cfg.layers[k].r
		var d := Vector3(sin(0.6), 0.09, cos(0.6)); o.append(["ring%d" % k, wb, d * r, -d, [r * d.length()]])
	return o

func _props() -> Array:
	var RL = load("res://scripts/level/routes/routes_look.gd"); var CH = load("res://scripts/level/layout/chaos.gd")
	var o := []
	for e in [["gantry", "rt_sign_gantry", Vector3(2.2, 4.2, 0), Vector3(0.4, 0.05, 1)], ["poster", "rt_poster_board", Vector3(0, 1.3, 0), Vector3(0.4, 0.1, 1)],
		["gate", "rt_lantern_gate", Vector3(0, 4.6, 1.5), Vector3(1, 0.1, 0.5)], ["twin", "rt_lamp_twin", Vector3(0, 3.0, 0), Vector3(0.4, 0.05, 1)],
		["mast", "rt_flood_mast", Vector3(0, 6.0, 0), Vector3(0.4, 0.05, 1)], ["glamp", "rt_garden_lamp", Vector3(0, 1.8, 0), Vector3(0.4, 0.05, 1)],
		["flowers", "rt_flowers_a", Vector3(0, 0.6, 0), Vector3(0.4, 0.3, 1)], ["tower", "rt_cable_tower", Vector3(0, 6.0, 0), Vector3(0.5, 0.05, 1)],
		["girder", "rt_girder_bay", Vector3(0, 0.5, 0), Vector3(1, 0.1, 0.5)]]:
		o.append([e[0], _mesh(RL.kit(e[1]).mesh), e[2], e[3]])
	for e in [["tram", "tram_car", Vector3(0, 2.6, 0)], ["sacks", "sandbags", Vector3(0, 0.4, 0)], ["rubble", "rubble", Vector3(0, 0.3, 0)]]:
		o.append([e[0], _mesh(CH.mesh_of(e[1]), Vector3(0, 0.05, 0)), e[2], Vector3(0.9, 0.2, 0.6)])
	var M5 = load("res://scripts/level/mat500/mat500.gd"); var lv := Node3D.new()
	for j in 5:
		var g := MeshInstance3D.new(); g.mesh = M5.puff(j % 2 == 0); g.position = Vector3(j * 1.5 - 3.0, 0.7, 0); g.scale = Vector3.ONE * (1.6 if j % 2 == 0 else 0.9)
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.albedo_color = [Color(0.36, 0.55, 0.24), Color(0.85, 0.5, 0.6)][j / 3]; m.roughness = 0.85
		g.material_override = m; lv.add_child(g)
	o.append(["leaves", lv, Vector3(0, 0.7, 0), Vector3(0.2, 0.2, 1)])
	var h := Node3D.new()
	var wall := MeshInstance3D.new(); wall.mesh = BoxMesh.new(); wall.scale = Vector3(16, 5, 0.5); wall.position = Vector3(0, 2.5, -0.25)
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.72, 0.68, 0.6); wall.material_override = wm; h.add_child(wall)
	var l = load("res://scripts/level/look64/look64.gd"); l._cat = "docks"; l._rng.seed = 6464
	var at := func(x: float) -> Transform3D: return Transform3D(Basis(), Vector3(x, 0, 0))
	l._conduit(at.call(-4.0), 3.6); l._pipe(at.call(-1.5), 4.4); l._kerb(at.call(1.0)); l._wall_lamp(at.call(1.5)); l._vent(at.call(3.6)); l._rail_dressing(at.call(5.4)); l._flush(h)
	o.append(["wall", h, Vector3(0, 2.0, 0), Vector3(0.2, 0.1, 1)])
	return o

func _process(_dt: float) -> bool:
	if not ready_: return false
	if i >= steps.size(): print("[g630] bench done in %d ms" % (Time.get_ticks_msec() - t0)); return true
	var p: Array = steps[i][0]; var d: float = steps[i][1]; var v: String = steps[i][2]
	if t == 0:
		for q in props: q[1].visible = q == p
	if t == 0 and v.begins_with("g631:"):      # the far view's own switch, both in one run: the birds stop at another beat each launch
		for g in p[1].find_children("*", "GeometryInstance3D", true, false): if g.material_override is ShaderMaterial: g.material_override.set_shader_parameter("g631", float(v.substr(5)))
	if t == 0 and fixer and v.contains(":"):
		for e in v.split(","):
			for m in fixer._held.values(): if m: m.set_shader_parameter("g630_" + e.get_slice(":", 0), float(e.get_slice(":", 1)))
	if _a("--times") != "": print("[g630] %s %d: %d ms" % [p[0], t, Time.get_ticks_msec() - last]); last = Time.get_ticks_msec()
	var n: int = t - 14
	if n >= 0:
		var a: Image = views[0].get_texture().get_image(); var b: Image; if a.get_width() > W: a = a.get_region(Rect2i((a.get_size() - Vector2i(W, H)) / 2, Vector2i(W, H)))
		var bk := "%s %d %d" % [p[0], int(d), n]
		if perfect.has(bk): b = perfect[bk]
		else: b = views[1].get_texture().get_image(); b.shrink_x2(); b.shrink_x2(); perfect[bk] = b      # (the first setting's: list min:0 first)
		if v != "as is": DirAccess.make_dir_recursive_absolute(out + "_" + v.replace(":", "").replace(",", "_"))
		var f := FileAccess.open("%s/%s_%03d_%02d.bin" % [out + ("" if v == "as is" else "_" + v.replace(":", "").replace(",", "_")), p[0], int(d), n], FileAccess.WRITE)
		for im in [a, b]: im.convert(Image.FORMAT_RGB8); f.store_buffer(im.get_data())
		if n + 1 >= FRAMES: i += 1; t = 0; return false
	views[1].render_target_update_mode = SubViewport.UPDATE_ALWAYS if n >= -1 and not perfect.has("%s %d %d" % [p[0], int(d), n + 1]) else SubViewport.UPDATE_DISABLED     # the big one only when it is kept
	for c in cams:
		c.global_position = p[2] + (p[3] as Vector3).normalized() * d; c.look_at(p[2])
		c.rotate_object_local(Vector3.UP, pan * (t - 24) * 0.25 * deg_to_rad(cams[0].fov) / H); c.rotate_object_local(Vector3.RIGHT, pan * (t - 24) * 0.07 * deg_to_rad(cams[0].fov) / H)
		c.reset_physics_interpolation()
	t += 1
	return false
