extends SceneTree
## img499 Forward+ bench (test tool, no level; runs on software Vulkan):
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 --fixed-fps 60 \
##     -s res://scripts/level/img499/img499_bench.gd -- --out=<dir> [--fix] [--only=towers,walls]
## The picture is a 960x540 cut-out of the game's 1080-line view, panned a quarter pixel a frame with the game's TAA.
## towers: the docks' own far towers and spires. walls: hazard paint, mast stripes, painted panels, planks, bales, flagstones,
## lantern paper and container paint, side by side at 5, 25 and 60 m.
var args := OS.get_cmdline_user_args()
var out := "/tmp/o/b499"
var cam: Camera3D
var world: Node3D
var steps := []          # [name, camera transform, group shown]
var i := 0
var t := 0
var ready := false

func _a(k: String, d := "") -> String:
	for a in args:
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
		if a == k: return "1"
	return d

func _initialize() -> void:
	out = _a("--out", out); DirAccess.make_dir_recursive_absolute(out)
	world = Node3D.new(); root.add_child(world)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.74, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.5
	we.environment = e; world.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); sun.light_energy = 1.4; world.add_child(sun)
	cam = Camera3D.new(); cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(35.0)) * 0.5)); cam.far = 1200.0
	world.add_child(cam); cam.current = true
	root.use_taa = true; root.msaa_3d = Viewport.MSAA_2X

## a box carrying what kitbash.gdshader reads (y_junk_retrofit.gd bakes the same)
func _kit_box(s: Vector3) -> ArrayMesh:
	var a := BoxMesh.new().surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c0 := PackedFloat32Array(); var c1 := PackedFloat32Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array()
	for k in v.size():
		v[k] *= s
		c0.append_array([v[k].x, v[k].y, v[k].z, 0.0]); c1.append_array([n[k].x, n[k].y, n[k].z, 0.0])
		uv.append(Vector2(s.x, s.y) * 0.5); uv2.append(Vector2(s.z * 0.5, 0))
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_CUSTOM0] = c0; a[Mesh.ARRAY_CUSTOM1] = c1
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	return m

func _kit_mat(wood: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/kitbash.gdshader")
	m.set_shader_parameter("wood", wood); m.set_shader_parameter("rust", 0.2); m.set_shader_parameter("chip", 0.2)
	return m

func _setup() -> void:
	var towers := Node3D.new(); world.add_child(towers)
	load("res://scripts/level/docks/sky.gd")._towers(towers)
	var walls := Node3D.new(); walls.position.y = 500.0; world.add_child(walls)
	var bale := ShaderMaterial.new(); bale.shader = load("res://shaders/bale.gdshader")
	var stone := ShaderMaterial.new(); stone.shader = load("res://scripts/level/gardens/garden_kit.gd")._flag_shader()
	var paper := ShaderMaterial.new(); paper.shader = Shader.new()
	paper.shader.code = "shader_type spatial;\n" + load("res://scripts/level/look183/look183.gd").PAPER_FN + "void fragment() {\n\tALBEDO = vec3(1.0, 0.6, 0.3) * l183_pat(UV, NORMAL, VIEW);\n}"
	var box := ShaderMaterial.new(); box.shader = load("res://scripts/level/sharp182/container_crisp.gdshader")
	box.set_shader_parameter("tint", Color(0.25, 0.5, 0.55)); box.set_shader_parameter("half_ext", Vector3(1.5, 1.2, 0.2))
	var mats := [load("res://scripts/level/yard/arena_look.gd").steel_mat("hazard", false), load("res://scripts/level/look47/look47_mats.gd").steel("haz"), _kit_mat(0.0), _kit_mat(1.0), bale, stone, paper, box]
	for k in mats.size():
		var g := MeshInstance3D.new(); walls.add_child(g)
		g.position = Vector3(-4.8 + (k % 4) * 3.2, 1.3 - (k / 4) * 2.6, 0)
		if k == 6:
			var sp := SphereMesh.new(); sp.radius = 0.3; sp.height = 0.6
			g.mesh = sp
		else: g.mesh = _kit_box(Vector3(3.0, 2.4, 0.4))
		g.material_override = mats[k]
	if _a("--fix") != "":
		var I = load("res://scripts/level/img499/img499.gd")
		print("[img499] bench: ", I.patch_all(world), " failed ", I.failed)
	for y in [0.0, 120.0]: steps.append(["towers_%03d" % y, Transform3D(Basis(Vector3.UP, deg_to_rad(y)), Vector3(0, 12, 0)), towers])
	for d in [5.0, 25.0, 60.0]: steps.append(["walls_%03d" % d, Transform3D(Basis(), Vector3(-1.6 if d < 9.0 else 0.0, 500.0, d)), walls])
	var only := _a("--only").split(",", false)
	if only.size(): steps = steps.filter(func(s): return only.has(s[0].get_slice("_", 0)))

func _process(_dt: float) -> bool:
	if not ready: _setup(); ready = true; return false
	if i >= steps.size(): print("[img499] bench done"); return true
	var s: Array = steps[i]
	for q in steps: q[2].visible = q[2] == s[2]
	cam.transform = s[1]
	cam.rotate_object_local(Vector3.UP, t * 0.25 * deg_to_rad(cam.fov) / root.size.y)
	t += 1
	if t >= 18:
		root.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, s[0], t - 18])
		if t >= 18 + 16: i += 1; t = 0
	return false
