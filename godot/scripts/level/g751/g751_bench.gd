extends SceneTree
## g751 bench (test tool, no level): the far view (painted rings, far towers, floating districts, islets) from the Crane Bot arena on Forward+,
## in the light g751_dump.gd wrote down in the running level, beside a perfect picture of the same instant.
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 64x64 --fixed-fps 60 \
##     -s res://scripts/level/g751/g751_bench.gd -- --quality=pc --light=<dump.json> --out=<dir> [--yaw=0,45,..] [--pitch=2] [--frames=10] [--pan=0] [--size=1920x1080] [--settle=600] [--perfect=0]
## <yaw>_<frame>.png = as the game draws it (TAA, 2x MSAA, mip bias -0.5), <yaw>_<frame>p.png = twice the size, 4x MSAA, shrunk.
class Fake extends Node3D:
	var env: Environment; var sun: DirectionalLight3D; var islands := {}; var heights := {}; var thicks := {}
	var blinkers := []; var lanes := []; var flocks := []; var horns := []; var spinners := []; var movers := []; var spins := []
	var mat_dark: Material
var args := OS.get_cmdline_user_args()
var out := _a("--out", "/tmp/g751")
var w: Fake
var keep := []
var svs := []
var cams := []
var f := 0
var k := 0
var j := 0
var yaws := Array(_a("--yaw", "0,60,120,180,240,300").split_floats(","))
var frames := int(_a("--frames", "10"))
var settle := int(_a("--settle", "1500"))
var eye := Vector3(0, 3, -150)
var t0 := 0

func _a(key: String, d := "") -> String:
	for a in args: if a.begins_with(key + "="): return a.substr(key.length() + 1)
	return d

func _setup() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	w = Fake.new(); w.name = "Level"; root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new(); mn._build_environment(); keep.append(mn)
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	w.env = mn.env; w.sun = mn.sun; w.mat_dark = StandardMaterial3D.new()
	root.get_node("Game").main = w; root.get_node("Game").level = w
	for x in ["sdfgi_enabled", "volumetric_fog_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled"]: w.env.set(x, false)      # near things only, and slow on a processor
	w.env.sky.radiance_size = Sky.RADIANCE_SIZE_32; w.sun.shadow_enabled = false
	load("res://scripts/level/docks/sky.gd").build(w, w)
	for x in w.lanes: x.node.position = (x.a as Vector3).lerp(x.b, x.u)
	for x in w.flocks: x.node.position = x.c
	var B = load("res://scripts/level/below84/below84.gd").new(); B.name = "Below84"; w.add_child(B); B.L = w; B.env = w.env; B.sun = w.sun; B._sea(); B._rocks()
	var wb = load("res://scripts/level/sky/world_beyond.gd").new(); wb.name = "WorldBeyond"; w.add_child(wb); wb.build("skyharbor")
	var s1 = load("res://scripts/level/sky171/sky171.gd").new(); s1.name = "Sky171"; w.add_child(s1); s1.build(w)
	s1._mat.shader = load("res://scripts/level/keel544/keel544.gd").shader(s1._mat.shader)
	for p in ["sky429/sky429", "atmos495/atmos495", "cloud534/cloud534", "planet540/planet540", "tower514/tower514"]:
		var n: Node = load("res://scripts/level/%s.gd" % p).new(); n.name = p.get_file().capitalize()
		if "L" in n: n.L = w
		w.add_child(n)
	for p in [Vector3(60, -6, -120), Vector3(-10, 2, -110), Vector3(170, -4, 40), Vector3(150, 6, 90), Vector3(-130, -8, 90)]:
		load("res://scripts/level/docks_dressing.gd").place(w, "island", p, p.x, 26.0, false)
	if not args.has("--no-g751"):
		var g = load("res://scripts/level/g751/g751.gd").new(); g.L = w; w.add_child(g)
	print("[g751] img499 ", load("res://scripts/level/img499/img499.gd").patch_all(w))
	var sz := _a("--size", "1920x1080").split("x"); var size := Vector2i(int(sz[0]), int(sz[1]))
	if _a("--eye") != "": var q := _a("--eye").split_floats(","); eye = Vector3(q[0], q[1], q[2])
	for big in (2 if _a("--perfect", "1") == "1" else 1):
		var sv := SubViewport.new(); sv.world_3d = root.world_3d; sv.size = size * (1 + big); sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if big: sv.msaa_3d = Viewport.MSAA_4X; sv.mesh_lod_threshold = 0.5
		else: sv.use_taa = _a("--aa", "taa") == "taa"; sv.msaa_3d = Viewport.MSAA_2X; sv.texture_mipmap_bias = -0.5
		var c := Camera3D.new(); c.fov = float(_a("--fov", "70")); c.far = 4000.0; sv.add_child(c); root.add_child(sv); c.current = true; svs.append(sv); cams.append(c)
	_light()

## the sky, fog, grade and sun of a moment in the level
func _light() -> void:
	if _a("--light") == "": return
	var d: Dictionary = str_to_var(FileAccess.get_file_as_string(_a("--light")))
	for x in d.env: if not x in ["sdfgi_enabled", "volumetric_fog_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled"]: w.env.set(x, d.env[x])
	for x in d.sky: w.env.sky.sky_material.set_shader_parameter(x, d.sky[x])
	w.sun.light_color = d.sun_color; w.sun.light_energy = d.sun_energy; w.sun.global_basis = d.sun_basis

func _process(_d: float) -> bool:
	f += 1
	if f == 2: _setup()
	if f < 3: return false
	if f < settle:       # the sky's late pieces take turns, by game time
		for s in svs: s.disable_3d = f > 4
		return false
	if f == settle:
		_light(); t0 = Time.get_ticks_msec()
		for s in svs: s.disable_3d = false
	if j >= yaws.size(): return true
	var warm := 10
	var pan: float = float(_a("--pan", "0")) * deg_to_rad(cams[0].fov) / svs[0].size.y      # pixels a frame
	if k > warm:
		for i: int in svs.size():
			var im: Image = svs[i].get_texture().get_image()
			if i == 1: im.shrink_x2()
			im.save_png("%s/%03d_%02d%s.png" % [out, int(yaws[j]), k - warm - 1, "p" if i else ""])
		if k - warm >= frames: k = 0; j += 1; print("[g751] %d done at %d s" % [j, (Time.get_ticks_msec() - t0) / 1000]); return false
	if svs.size() > 1: svs[1].render_target_update_mode = SubViewport.UPDATE_ALWAYS if k >= warm else SubViewport.UPDATE_DISABLED
	for c: Camera3D in cams:
		c.global_position = eye; c.rotation = Vector3(deg_to_rad(float(_a("--pitch", "3"))) + pan * (k - warm) * 0.3, deg_to_rad(-yaws[j]) + pan * (k - warm), 0)
	if args.has("--times"): print("[g751] frame %d at %d ms" % [k, Time.get_ticks_msec() - t0])
	k += 1
	return false
