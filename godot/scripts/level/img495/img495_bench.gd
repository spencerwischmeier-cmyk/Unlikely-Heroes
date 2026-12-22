extends SceneTree
## img495 Forward+ bench (test tool, no level; runs on software Vulkan):
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 --fixed-fps 60 \
##     -s res://scripts/level/img495/img495_bench.gd -- --mode=acne|thin --out=<dir> [--fix] [--aa=taa|taa0|off]
## acne: white convex solids (sphere, tank, box, a wall at a grazing angle to the sun) under the game's sun, seen from
##       distances that fall in each cascade; each is drawn casting and not casting. A convex solid can't shade its own
##       sunlit side, so any difference there is shadow acne.
## thin: a rack of pipes and rods 1.4 to 10 cm thick in one MultiMesh, against the sky and against a wall, from 30 to 120 m, panned
##       0.25 px a frame.
var args := OS.get_cmdline_user_args()
var out := "/tmp/o/bench"
var cam: Camera3D
var world: Node3D
var steps := []      # [name, Callable setup, warm frames, saves]
var i := 0
var t := 0
var target := Vector3.ZERO
var dir := Vector3.BACK
var dist := 10.0
var pan := 0.0
var fix := false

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
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.15
	we.environment = e; world.add_child(we)
	var sun := DirectionalLight3D.new()            # main.gd's sun as shadow253 leaves it
	sun.basis = Basis(Vector3(-0.8660254, 0, -0.5), Vector3(-0.25, 0.8660254, 0.4330127), Vector3(0.4330127, 0.5, -0.75))
	sun.light_energy = 1.0 if _a("--mode", "acne") == "acne" else 2.0
	sun.shadow_enabled = true; sun.shadow_bias = float(_a("--bias", "0.1")); sun.shadow_normal_bias = float(_a("--nbias", "1.2")); sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 160.0; sun.directional_shadow_blend_splits = true
	world.add_child(sun)
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	cam = Camera3D.new(); cam.fov = 58.0; cam.far = 600.0; world.add_child(cam); cam.current = true
	var aa := _a("--aa", "off" if _a("--mode", "acne") == "acne" else "taa")
	root.use_taa = aa.begins_with("taa"); root.msaa_3d = Viewport.MSAA_2X if aa == "taa" else Viewport.MSAA_DISABLED
	if _a("--mode") == "two": _two_sided()
	elif _a("--mode") == "cable": _cables()
	elif _a("--mode", "acne") == "acne": _acne(sun)
	else: _thin()

func _white(c := Color(0.7, 0.7, 0.7)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 1.0; m.metallic_specular = 0.0; return m

func _mi(mesh: Mesh, x: Transform3D) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = _white(); m.transform = x; world.add_child(m); return m

func _acne(sun: DirectionalLight3D) -> void:
	var z := sun.global_basis.z if sun.is_inside_tree() else sun.basis.z    # toward the sun
	var flat := Vector3(z.x, 0, z.z).normalized()
	var sph := SphereMesh.new(); sph.radius = 2.0; sph.height = 4.0; sph.radial_segments = 128; sph.rings = 64
	var cyl := CylinderMesh.new(); cyl.top_radius = 1.5; cyl.bottom_radius = 1.5; cyl.height = 5.0; cyl.radial_segments = 96
	var box := BoxMesh.new(); box.size = Vector3(4, 4, 4)
	var wall := BoxMesh.new(); wall.size = Vector3(8, 4, 0.4)
	var side := Vector3.UP.cross(flat)
	var solids := []
	solids.append(_mi(sph, Transform3D(Basis(), side * -9.0 + Vector3.UP * 2.5)))
	solids.append(_mi(cyl, Transform3D(Basis(), side * -4.0 + Vector3.UP * 2.5)))
	solids.append(_mi(box, Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z) + 0.6), side * 1.5 + Vector3.UP * 2.5)))
	for k in [0]:      # a wall the sun only just grazes (10 degrees off its plane)
		solids.append(_mi(wall, Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z) + deg_to_rad(78.0)), side * 7.5 + Vector3.UP * 2.5)))
	for d in [10.0, 22.0, 50.0, 110.0]:
		for on in [true, false]:
			steps.append(["acne_%03d_%s" % [d, "cast" if on else "ref"], func():
				target = Vector3.UP * 2.5 + side * -1.0; dir = (flat + Vector3.UP * 0.35 + side * 0.25).normalized(); dist = d
				cam.fov = rad_to_deg(2.0 * atan(6.5 / d))          # same framing at every distance
				for s in solids: s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 5, 1])

## two: 1.5 m sheets over a floor as shadows-only pieces, facing up (left) and down (right), one row per way to draw both sides
func _two_sided() -> void:
	var fl := BoxMesh.new(); fl.size = Vector3(20, 0.2, 20); _mi(fl, Transform3D(Basis(), Vector3(0, -0.1, 0)))
	var std := StandardMaterial3D.new(); std.cull_mode = BaseMaterial3D.CULL_DISABLED
	var own := ShaderMaterial.new(); own.shader = Shader.new(); own.shader.code = "shader_type spatial;\nrender_mode cull_disabled;\nvoid vertex() { VERTEX += NORMAL * 0.0001; }"
	var rows := [_white(), std, own]
	for r in rows.size():
		for up in 2:
			var q := QuadMesh.new(); q.size = Vector2(1.5, 1.5)
			var m := _mi(q, Transform3D(Basis(Vector3.RIGHT, PI / 2 * (-1 if up == 0 else 1)), Vector3(-2.0 + up * 4.0, 1.5, -5.0 + r * 4.0)))
			m.material_override = rows[r]; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	steps.append(["two", func(): target = Vector3(0, 0, 0.1); dir = Vector3(0, 1, 0.05).normalized(); dist = 16.0, 5, 1])

## cable: the level's three kinds of built cable (look47's and life147's swaying shaders, the mast's plain one), 4 cm, 60 and 120 m
func _cables() -> void:
	var I = load("res://scripts/level/img495/img495.gd")
	var node = I.new()
	for k in 3:
		var L47 = load("res://scripts/level/look47/look47.gd").new()
		L47.cables.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 3: L47.cable(Vector3(-16, 12.0 - k * 4.0 - j, 0), Vector3(14, 9.0 - k * 4.0 + j, 0), 1.0, 0.04)
		var mi := MeshInstance3D.new(); mi.mesh = L47.cables.commit(); L47.free()
		var m: Material
		if k == 0: m = load("res://scripts/level/look47/look47_mats.gd").cable(0.0)
		elif k == 1: m = ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = load("res://scripts/level/life147/life147.gd").SHADER; m.set_shader_parameter("mode", 1.0); m.set_shader_parameter("amp", 0.0); m.set_shader_parameter("albedo", Color(0.1, 0.1, 0.12))
		else: m = _white(Color(0.1, 0.1, 0.12))
		mi.material_override = m; world.add_child(mi)
		if fix:
			var r: float = I._tube_r(mi.mesh)
			var c: ShaderMaterial = I.thin_copy(m, AABB(), r) if k == 2 else node._cable_copy(m, r)
			print("[img495] cable %d radius %.3f %s" % [k, r, c != null])
			mi.set_meta("m", c); RenderingServer.instance_geometry_set_material_override(mi.get_instance(), c.get_rid())
	root.set_meta("keep", node._keep); node.free()
	for d in [60.0, 120.0]: steps.append(["cable_%03d" % d, func(): target = Vector3(-1, 6, 0); dir = Vector3.BACK; dist = d, 10, 6])

func _thin() -> void:
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.5; cyl.bottom_radius = 0.5; cyl.height = 1.0; cyl.radial_segments = 8; cyl.rings = 1
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = cyl
	var xs := []; var cs := []
	var th := [0.014, 0.022, 0.035, 0.05, 0.06, 0.1]
	for row in 2:      # row 0 in front of the sky, row 1 in front of a wall
		for k in th.size():
			for j in 3:
				var o := Vector3(-13.0 + k * 4.4 + j * 0.9, 9.0 - row * 7.0, 0)
				var b := Basis(Vector3.BACK, [0.0, 0.12, 1.45][j]) * Basis.from_scale(Vector3(th[k], 5.0 if j < 2 else 3.5, th[k]))
				xs.append(Transform3D(b, o)); cs.append(Color(0.18, 0.19, 0.21) if row == 0 else Color(0.85, 0.8, 0.7))
	mm.instance_count = xs.size()
	for k in xs.size(): mm.set_instance_transform(k, xs[k]); mm.set_instance_color(k, cs[k])
	var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.5; m.metallic = 0.4
	g.material_override = m; world.add_child(g)
	if fix: g.material_override = load("res://scripts/level/img495/img495.gd").thin_copy(m)
	var w := BoxMesh.new(); w.size = Vector3(60, 7, 0.5)
	var wm := _mi(w, Transform3D(Basis(), Vector3(0, 2.0, -3.0))); wm.material_override = _white(Color(0.35, 0.33, 0.3))
	for d in [6.0, 30.0, 60.0, 90.0, 120.0]:
		steps.append(["thin_%03d" % d, func(): target = Vector3(-1.5, 5.5, 0); dir = Vector3.BACK; dist = d, 10, 14 if d > 6.0 else 1])

func _process(_dt: float) -> bool:
	if i >= steps.size(): print("[img495] bench done"); return true
	var s: Array = steps[i]
	if t == 0: s[1].call(); pan = 0.0
	cam.position = target + dir * dist
	cam.look_at(target)
	if s[3] > 1:
		pan += 0.25
		cam.rotate_y(pan * deg_to_rad(cam.fov) / root.size.y)
	t += 1
	if t > s[2] + 1:
		var n: int = t - s[2] - 2
		root.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, s[0], n])
		if n + 1 >= s[3]: i += 1; t = 0
	return false
