extends SceneTree
## o629 bench (test tool, no level): the real far view on its own, from six edges of the islands, on software Vulkan:
##   VK_ICD_FILENAMES=<lvp_icd.json> xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 480x270 \
##     --fixed-fps 60 -s res://scripts/level/o629/o629_bench.gd -- --quality=pc --pop222-force --out=<dir> [--no-o629] [--parts] [--only=up,plaza_s]
## A still and the time per frame of each view (compare a run with one with --no-o629); --parts draws the sky, puffs, high clouds and rock alone
## and swaps each one's shader with and without the edit in blocks of 5 frames (use 960x540 for it). Software Vulkan makes lit, textured things look far
## dearer than they are on a card, so only compare a part with itself.
const VIEWS := [["plaza_s", Vector3(-22, 2.2, 14), Vector3(-22, -30, -40)], ["docks_out", Vector3(86, 3, 10), Vector3(250, -5, 120)], ["terrace_down", Vector3(-80, 3, 40), Vector3(-130, -30, 60)],
	["gardens_out", Vector3(-70, 12, -14), Vector3(-160, -5, -80)], ["mast_down", Vector3(16, 23, -52), Vector3(40, -35, -90)], ["up", Vector3(0, 3, 40), Vector3(60, 45, -40)]]
var N := 10 if OS.get_cmdline_user_args().has("--parts") else 2
class Fake extends Node3D:
	var env: Environment; var sun: DirectionalLight3D; var islands := {}; var heights := {}; var thicks := {}
	var blinkers := []; var lanes := []; var flocks := []; var horns := []; var spinners := []
var args := OS.get_cmdline_user_args()
var out := "/tmp/o629"
var w: Fake
var cam: Camera3D
var f := 0
var jobs := []      # [view, part hidden or ""]
var j := 0
var k := 0
var t0 := 0
var parts := {}

func _initialize() -> void:
	for a in args: if a.begins_with("--out="): out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out)

func _setup() -> void:
	w = Fake.new(); root.add_child(w); root.get_node("Game").main = w
	var e := Environment.new(); var s := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky_skyharbor.gdshader")
	s.radiance_size = Sky.RADIANCE_SIZE_32; s.sky_material = sm
	e.background_mode = Environment.BG_SKY; e.sky = s; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.62, 0.7, 0.9)
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	w.env = e; var we := WorldEnvironment.new(); we.environment = e; w.add_child(we)
	w.sun = DirectionalLight3D.new(); w.sun.rotation_degrees = Vector3(-30, 150, 0); w.sun.light_color = Color(1.0, 0.84, 0.66); w.sun.light_energy = 2.6; w.add_child(w.sun)
	cam = Camera3D.new(); cam.fov = 70; cam.far = 4000; w.add_child(cam); cam.current = true
	load("res://scripts/level/docks/sky.gd").build(w, w)
	for x in w.lanes: x.node.position = (x.a as Vector3).lerp(x.b, x.u)      # (docks/anim.gd moves them in the game)
	for x in w.flocks: x.node.position = x.c
	var B = load("res://scripts/level/below84/below84.gd").new(); B.name = "Below84"; w.add_child(B); B.L = w; B.env = e; B.sun = w.sun; B._sea(); B._rocks()
	for p in ["sky429/sky429", "atmos495/atmos495", "cloud534/cloud534", "planet540/planet540", "tower514/tower514"]:
		var n: Node = load("res://scripts/level/%s.gd" % p).new(); n.name = p.get_file().capitalize()
		if "L" in n: n.L = w
		w.add_child(n)
	# the rock cones under the islands, with keel544's shader, and the islets by the mast
	var rm := ShaderMaterial.new(); rm.shader = load("res://scripts/level/keel544/keel544.gd").shader(load("res://shaders/sky171_rock.gdshader"))
	if args.has("--parts"):      # unlit: the lighting of a big rock drowns its pattern in this renderer's numbers
		var us := Shader.new(); us.code = rm.shader.code.replace("render_mode cull_back;", "render_mode cull_back, unshaded;").replace("	ALBEDO = c;", "	ALBEDO = c + NORMAL * 0.01;"); rm.shader = us
	var rocks := Node3D.new(); rocks.name = "Rocks"; w.add_child(rocks)
	for i in 14:
		var c := CylinderMesh.new(); c.top_radius = 12.0; c.bottom_radius = 1.5; c.height = 26.0
		var m := MeshInstance3D.new(); m.mesh = c; m.material_override = rm; m.position = Vector3(cos(i * 1.7), 0, sin(i * 1.7)) * (35.0 + i * 22.0) + Vector3(0, -20, 0); rocks.add_child(m)
	for p in [] if args.has("--parts") else [Vector3(60, -6, -120), Vector3(-10, 2, -110), Vector3(170, -4, 40), Vector3(150, 6, 90), Vector3(-130, -8, 90)]:
		load("res://scripts/level/docks_dressing.gd").place(rocks, "island", p, p.x, 26.0, false)

## --parts: one kind of thing drawn alone, its shader with and without o629 in turn (blocks of 5 frames), and nothing at all
var ab := []        # [name, [[material, shader with, shader without]]]
var ab_i := 0; var ab_r := 0; var ab_f := 0; var ab_ms := {}
func _twins(n: String, pairs: Array, mats: Array) -> void:
	var l := []
	for m: ShaderMaterial in mats:
		var code := m.shader.code
		for p in pairs: code = code.replace(p[1], p[0])
		if code == m.shader.code: print("[o629] ", n, ": no edit in this shader"); continue
		var o := Shader.new(); o.code = code; l.append([m, m.shader, o])
	ab.append([n, l])

func _ab(v: Array) -> bool:
	if ab.is_empty():
		for n in _all(): if not n is Light3D: n.layers = 0
		var O = load("res://scripts/level/o629/o629.gd"); var rm: Material = w.get_node("Rocks").get_child(0).material_override
		_twins("nothing", [], []); _twins("sky", O.SKY, [w.env.sky.sky_material]); _twins("puffs", O.PUFF, [_group("puffs")[0].material_override])
		_twins("high", O.HIGH, [_group("high")[0].material_override]); _twins("rock", O.ROCK.map(func(p): return p.map(func(t): return t)), [rm])
	if ab_i == 0 and ab_r == 0 and ab_f == 0: cam.look_at_from_position(v[1], v[2])
	var e: Array = ab[ab_i]; var on := ab_r % 2 == 0
	if ab_f == 0:
		if ab_r == 0: _show(e[0], true)
		for m in e[1]: _swap(m[0], m[1] if on else m[2])
	if ab_f == 1: t0 = Time.get_ticks_usec()
	if ab_f == 6:
		ab_ms.get_or_add([e[0], on], []).append((Time.get_ticks_usec() - t0) / 5000.0); ab_f = 0; ab_r += 1
		if ab_r == 20:
			var a: Array = ab_ms[[e[0], true]]; var b: Array = ab_ms[[e[0], false]]; var d := []
			for q in range(2, 10): d.append(b[q] - a[q])      # (the first two: shaders still being made ready)
			d.sort(); a = a.slice(2); b = b.slice(2); a.sort(); b.sort()
			print("[o629] AB %s %s with %.1f without %.1f ms, saved by pair %s" % [v[0], e[0], (a[3] + a[4]) / 2, (b[3] + b[4]) / 2, d.map(func(x): return snappedf(x, 0.1))])
			ab_ms.clear(); _show(e[0], false); ab_r = 0; ab_i += 1
			for m in e[1]: _swap(m[0], m[1])
			if ab_i == ab.size(): ab_i = 0; j += 1
		return false
	ab_f += 1
	return false

func _swap(m: ShaderMaterial, sh: Shader) -> void:
	if m.shader == sh: return
	var keep := {}
	for p in m.shader.get_shader_uniform_list(): keep[p.name] = m.get_shader_parameter(p.name)
	m.shader = sh
	for q in keep: if keep[q] != null: m.set_shader_parameter(q, keep[q])

func _all() -> Array: return w.find_children("*", "VisualInstance3D", true, false)

func _group(n: String) -> Array:
	var sw := w.get_node("SkyWorld")
	match n:
		"sky": return []
		"puffs": return sw.get_children().filter(func(c): return c is MultiMeshInstance3D and c.material_override is ShaderMaterial and c.material_override.shader.code.contains("camera-facing billboard") and c.name != "Atmos495High")
		"high": return [sw.get_node_or_null("Atmos495High")]
		"thin clouds": return sw.get_children().filter(func(c): return c is MeshInstance3D and c.mesh is PlaneMesh)
		"floor": return [w.get_node("Below84/Sea")]
		"rock": return [w.get_node("Rocks")]
		"birds": return w.flocks.map(func(x): return x.node)
		"shafts": return sw.get_children().filter(func(c): return c is MeshInstance3D and c.material_override is ShaderMaterial and c.material_override.shader.code.contains("float along"))
		"towers": return sw.get_children().filter(func(c): return c is MultiMeshInstance3D and c.multimesh.instance_count >= 60 and not (c.material_override is ShaderMaterial and c.material_override.shader.code.contains("billboard")))
	return []

func _show(n: String, v: bool) -> void:
	if n == "sky": w.env.background_mode = Environment.BG_SKY if v else Environment.BG_COLOR
	for c in _group(n):
		if c == null: continue
		for g in [c] + c.find_children("*", "VisualInstance3D", true, false): if g is VisualInstance3D: g.layers = 1 if v else 0

func _process(_d: float) -> bool:
	f += 1
	if f == 2: _setup()
	if f < 1500:      # sky429, atmos495, cloud534, planet540 and tower514 take turns, by game time
		root.disable_3d = f > 4; return false
	if f == 1500:
		root.disable_3d = false
		if args.has("--parts"): w.env.background_mode = Environment.BG_COLOR
		for n in ["sky", "puffs", "high", "thin clouds", "floor", "rock", "birds", "shafts", "towers"]: parts[n] = _group(n).size()
		print("[o629] on ", not args.has("--no-o629"), " parts ", parts)
		var views := VIEWS
		for a in args: if a.begins_with("--only="): views = VIEWS.filter(func(v): return a.get_slice("=", 1).split(",").has(v[0]))
		for r in (0 if args.has("--parts") else 3): for v in views: jobs.append([v, "warm"])      # until a shader is ready Forward+ draws with a slow stand-in
		for v in views:
			if not args.has("--each") and not args.has("--parts"): jobs.append([v, ""])
			if args.has("--each"):      # everything out of sight but one thing at a time
				for n in _all():
					if not n is Light3D: n.layers = 0
				for n in _all(): if not n is Light3D: jobs.append([v, n])
			if args.has("--parts"): jobs.append([v, "ab"])
	if j >= jobs.size(): return true
	var v: Array = jobs[j][0]
	if jobs[j][1] is String and jobs[j][1] == "ab": return _ab(v)
	if jobs[j][1] is Node:
		var n: VisualInstance3D = jobs[j][1]
		if k == 0: n.layers = 1; cam.look_at_from_position(v[1], v[2])
		if k == 2: t0 = Time.get_ticks_usec()
		k += 1
		if k == 3:
			print("[o629] ONLY %s %.1f ms %s %s" % [v[0], (Time.get_ticks_usec() - t0) / 1000.0, w.get_path_to(n), n.get_class()]); n.layers = 0; k = 0; j += 1
		return false
	if k == 0:
		cam.look_at_from_position(v[1], v[2]); if not jobs[j][1] in ["", "warm"]: _show(jobs[j][1], true)
	if jobs[j][1] == "warm":
		k = 0; j += 1; return false
	if k == 2: t0 = Time.get_ticks_usec()
	if k == 2 + N:
		print("[o629] VIEW %s %s %.1f ms" % [v[0], "all" if jobs[j][1] == "" else "only " + jobs[j][1], (Time.get_ticks_usec() - t0) / 1000.0 / N])
		if jobs[j][1] == "": root.get_texture().get_image().save_png("%s/%s.png" % [out, v[0]])
		else: _show(jobs[j][1], false)
		k = -1; j += 1
	k += 1
	return false
