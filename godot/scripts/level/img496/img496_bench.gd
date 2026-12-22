extends SceneTree
## img496 Forward+ bench (test tool, no level; runs on software Vulkan): each surface drawn as it was (left) and with the
## close-up layer (right), at the size it has in the level (scaled to the texel density the census measured), 2.5 m away.
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 1920x1080 --fixed-fps 60 \
##     -s res://scripts/level/img496/img496_bench.gd -- --out=<dir> [--only=a,b] [--dist=2.5]
const I := preload("res://scripts/level/img496/img496.gd")
const PROPS := {"forklift": ["res://models/docks/forklift.glb", 46.0], "crates": ["res://models/docks/crates.glb", 77.0],
	"cable_spool": ["res://models/docks/cable_spool.glb", 85.0], "container": ["res://models/docks/container.glb", 31.0], "fountain": ["res://models/plaza/fountain.glb", 46.0]}
var out := "/tmp/o/bench"
var dist := 2.5
var world: Node3D
var cam: Camera3D
var tool: Node
var jobs: Array = []
var f := 0

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _initialize() -> void:
	out = _arg("--out", out); dist = float(_arg("--dist", "2.5"))
	DirAccess.make_dir_recursive_absolute(out)
	world = Node3D.new(); root.add_child(world)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.74, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.82, 1.0); e.ambient_light_energy = 0.45
	we.environment = e; world.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.6, 0.7, 0.0); sun.light_energy = 1.6; sun.light_color = Color(1.0, 0.9, 0.76); world.add_child(sun)
	cam = Camera3D.new(); cam.fov = 58.0; world.add_child(cam); cam.current = true
	tool = I.new()
	for k in ["grit", "paint"]: tool._tex[k] = ImageTexture.create_from_image(I.draw(k))
	var only := _arg("--only", "").split(",", false)
	for k: String in PROPS.keys() + ["luggage", "dressing_kit", "rubble", "bare_steel", "terrace_rock"]:
		if only.is_empty() or only.has(k): jobs.append(k)

func _pair(k: String) -> void:
	for c in world.get_children(): if c.name.begins_with("P"): c.free()
	for side in 2:
		var mi := MeshInstance3D.new(); mi.name = "P%d" % side
		var m: StandardMaterial3D
		if PROPS.has(k):
			var sc: Node = (load(PROPS[k][0]) as PackedScene).instantiate()
			var src := sc.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			mi.mesh = src.mesh; m = src.get_active_material(0); sc.free()
			var px: float = _density(mi.mesh) * m.albedo_texture.get_width()
			mi.scale = Vector3.ONE * (px / float(PROPS[k][1]))
		else:
			var b := BoxMesh.new(); b.size = Vector3(1.6, 1.6, 1.2); mi.mesh = b
			m = StandardMaterial3D.new()
			match k:
				"luggage": m.albedo_color = Color("2b9d96"); m.roughness = 0.74; m.metallic = 0.1
				"dressing_kit": m.albedo_color = Color("b5543a"); m.roughness = 0.75
				"rubble": m.albedo_color = Color("908777"); m.roughness = 0.9
				"bare_steel": m.albedo_color = Color("bec2c6"); m.roughness = 0.3; m.metallic = 0.6
				"terrace_rock": m = load("res://scripts/level/terrace/tkit.gd")._rock_mat(Color(0.93, 0.7, 0.5), Color(0.62, 0.4, 0.3), 0.16)
			mi.rotation = Vector3(0.0, 0.5, 0.0)
		var ab := mi.mesh.get_aabb(); var ext := ab.size * mi.scale
		var half := ab.get_center() * mi.scale
		var c: ShaderMaterial = tool._copy(m, k, null) if side else null
		world.add_child(mi)
		mi.material_override = c if c else m
		var gap := minf(ext.x * 0.5 + 0.1, 1.3) if PROPS.has(k) else 1.15
		mi.position = Vector3(gap if side else -gap, 0, -ext.z * 0.5) - half

func _process(_dt: float) -> bool:
	if jobs.is_empty(): tool.free(); return true
	var k: String = jobs[0]
	if f == 0:
		_pair(k)
		cam.position = Vector3(0, 0.35, dist); cam.look_at(Vector3(0, 0, -0.4))
	if f == 4:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, k])
		jobs.pop_front(); f = 0
		return false
	f += 1
	return false

static func _density(m: Mesh) -> float:
	var arr := m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]; var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var l := []
	for k in range(0, ix.size() / 3, maxi(1, ix.size() / 6000)):
		var a := ix[k * 3]; var b := ix[k * 3 + 1]; var c := ix[k * 3 + 2]
		var w := (v[b] - v[a]).cross(v[c] - v[a]).length()
		if w > 1e-9: l.append(sqrt(absf((uv[b] - uv[a]).cross(uv[c] - uv[a])) / w))
	l.sort()
	return l[l.size() / 2]
