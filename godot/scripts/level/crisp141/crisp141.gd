extends Node
## crisp141: material-level crispness audit and tune, PC tier (Forward+ or gl_compatibility with --quality=pc). Adds nothing to the scene.
## `--no-crisp141` turns it off. `--crisp141-stats` prints outlier counts and the worst offenders (use with --headless to audit).
## Sweeps StandardMaterial3D on existing meshes (a few hundred nodes per frame) and
##   - mirror-like: roughness < 0.18 with metallic > 0.5 and no texture -> roughness 0.30 (a clean sheen instead of sparkle)
##   - plastic: dielectric with roughness < 0.12 -> 0.22
##   - dull metal: textured, normal-mapped, metallic > 0.67 and roughness >= 0.8 (reads as flat grey) -> roughness 0.68, so it gets a readable sheen
##   - hard normal maps: normal_scale > 1.6 -> 1.2 (no more over-sharp, noisy specular)
##   - muddy: roughness == 1.0 with a normal map and specular on -> 0.92
##   - black holes: albedo luminance < 0.03 without emission/texture -> lifted to 0.05 (reads as a material, not a hole)
const Device := preload("res://scripts/device.gd")
const PER_FRAME := 250

var _stack: Array = []
var _seen := {}
var _n := {"mirror": 0, "plastic": 0, "normal": 0, "muddy": 0, "dullmetal": 0, "dark": 0, "total": 0}
var _worst: Array = []
var _hist := {}

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-crisp141") and not Device.phone()

static func install(L: Node3D) -> void:
	if not on(): return
	var n := new(); n.name = "Crisp141"
	L.add_child(n)

func _ready() -> void:
	_stack.append(get_parent().get_instance_id())

func _process(_dt: float) -> void:
	var budget := PER_FRAME
	while budget > 0 and not _stack.is_empty():
		var n := instance_from_id(_stack.pop_back()) as Node
		budget -= 1
		if n == null: continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is GeometryInstance3D: _fix(n)
	if _stack.is_empty():
		if OS.get_cmdline_user_args().has("--crisp141-stats"):
			print("[crisp141] ", _n)
			print("[crisp141] hist ", _hist)
			for w in _worst: print("[crisp141]   ", w)
		set_process(false)

func _fix(g: GeometryInstance3D) -> void:
	if g is GPUParticles3D or g is CPUParticles3D or g is Label3D: return
	if g.material_override != null: _up(g.material_override, g)
	if g is MeshInstance3D and g.mesh != null:
		for i in g.mesh.get_surface_count():
			var m := (g as MeshInstance3D).get_surface_override_material(i)
			if m == null: m = g.mesh.surface_get_material(i)
			if m != null: _up(m, g)

func _note(k: String, s: StandardMaterial3D, g: Node) -> void:
	_n[k] += 1
	if _worst.size() < 40: _worst.append("%s %s rough=%.2f met=%.2f nscale=%.2f alb=%s node=%s" % [k, s.resource_name, s.roughness, s.metallic, s.normal_scale, s.albedo_color, g.get_path()])

func _up(m: Material, g: Node) -> void:
	var id := m.get_instance_id()
	if _seen.has(id): return
	_seen[id] = true
	if not (m is StandardMaterial3D): return
	var s: StandardMaterial3D = m
	_n["total"] += 1
	if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or s.emission_enabled: return
	var stats := OS.get_cmdline_user_args().has("--crisp141-stats")
	if stats:
		var k := "r%d_m%d_t%d_n%d" % [int(s.roughness * 4.99), int(s.metallic * 2.99), 1 if s.albedo_texture != null else 0, 1 if s.normal_enabled else 0]
		_hist[k] = int(_hist.get(k, 0)) + 1
		if s.normal_enabled and s.normal_scale > 1.25 and _worst.size() < 60: _worst.append("nscale %.2f %s %s" % [s.normal_scale, s.normal_texture.resource_path if s.normal_texture else "-", g.get_path()])
	var tex := s.albedo_texture != null
	if s.metallic > 0.5 and s.roughness < 0.18 and not tex and s.metallic_texture == null and s.roughness_texture == null:
		_note("mirror", s, g)
		if not stats: s.roughness = 0.30
	elif s.metallic < 0.2 and s.roughness < 0.12 and s.roughness_texture == null and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		_note("plastic", s, g)
		if not stats: s.roughness = 0.22
	if tex and s.normal_enabled and s.metallic > 0.67 and s.roughness >= 0.8 and s.roughness_texture == null:
		_note("dullmetal", s, g)
		if not stats: s.roughness = 0.68
	if s.normal_enabled and s.normal_scale > 1.6:
		_note("normal", s, g)
		if not stats: s.normal_scale = 1.2
	if s.normal_enabled and s.roughness >= 0.999 and s.roughness_texture == null:
		_note("muddy", s, g)
		if not stats: s.roughness = 0.92
	if not tex and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		var c := s.albedo_color
		if c.get_luminance() < 0.03 and s.vertex_color_use_as_albedo == false:
			_note("dark", s, g)
			if not stats: s.albedo_color = Color(0.05, 0.05, 0.055)
