extends RefCounted
## i659 (`--no-i659` = off, PC only): the plants that still ignored Vesk give way to him, with react495's own push.
##   balls    the market's, terrace's and plaza's bushes, potted and clipped, and the low tree crowns (mat500 / leaf603 / leaf611),
##            the grass blades: plain materials, which wind225 and react495 can't reach. They keep their material; only the shader
##            under it is swapped for one with the same light and the push (shaders/leaf659.gdshader)
##   gardens  g636's hedges, flower stems, ground cover and lawn edge: the push is added to their shader (a stem bends with its bloom)
## Shader only: no nodes, no colliders, nothing per frame (react495 already sends where Vesk is).
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-i659")
static var _shaders := {}
static var stats := { materials = 0 }

static func on() -> bool: return ON and Device.tier() == "pc" and not Device.lite() and load("res://scripts/level/react495/react495.gd").part("touch")

## react495, for each plain material it meets once the level is built: true = it is one of ours and now gives way
static func take(m: Material) -> bool:
	var b := m as StandardMaterial3D
	if b == null or not (b.resource_name.begins_with("mat500_") or b.has_meta("i659")) or not on(): return false
	if b.get_meta("i659_done", 0) == b.get_instance_id(): return true      # by id: a duplicate carries the mark but not the shader
	if b.albedo_texture != null or b.normal_enabled or b.emission_enabled or b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return false
	RenderingServer.material_set_shader(b.get_rid(), _shader(b).get_rid())
	b.set_meta("i659_done", b.get_instance_id()); stats.materials += 1
	return true

static func _shader(b: StandardMaterial3D) -> Shader:
	var key := "%d%d%d%d%d" % [b.cull_mode, int(b.rim_enabled), int(b.backlight_enabled), int(b.vertex_color_use_as_albedo), int(b.vertex_color_is_srgb)]
	if _shaders.has(key): return _shaders[key]
	var R = load("res://scripts/level/react495/react495.gd"); R.ensure()
	var c := (load("res://shaders/leaf659.gdshader") as Shader).code.replace("//R495", R.HELPER)
	if b.cull_mode == BaseMaterial3D.CULL_DISABLED: c = c.replace("cull_back", "cull_disabled")
	if b.rim_enabled: c = c.replace("//RIM", "RIM = rim; RIM_TINT = rim_tint;")
	if b.backlight_enabled: c = c.replace("//BACK", "BACKLIGHT = backlight.rgb;")
	if not b.vertex_color_use_as_albedo: c = c.replace("albedo.rgb * COLOR.rgb", "albedo.rgb")
	if not b.vertex_color_is_srgb: c = c.replace("if (!OUTPUT_IS_SRGB)", "if (false)")
	var s := Shader.new(); s.code = c; _shaders[key] = s
	return s

## g636's leaf shader with the push. A stem bends from its foot, as far as its bloom does (react495's garden_foliage: 0.36); the low
## leaves stay rooted and their tips give. `give`: how much of that, for a clipped hedge a quarter (a dark box stands inside it)
static func garden(s: Shader) -> Shader:
	if not on(): return s
	if _shaders.has("g636"): return _shaders["g636"]
	var R = load("res://scripts/level/react495/react495.gd"); R.ensure()
	var c := s.code.replace("varying vec3 nrm;", "uniform float give = 1.0;      // i659\nvarying vec3 nrm;\n" + R.HELPER)
	c = c.replace("	nrm = (MODELVIEW_MATRIX", "	if (distance(w, r495_b.xyz) < 3.0 || r495_p0.w + r495_p1.w + r495_p2.w + r495_p3.w > 0.0)\n		VERTEX += inverse(mat3(MODEL_MATRIX)) * (r495_at(w) * ((0.36 * clamp(VERTEX.y, 0.0, 1.0) + 0.35 * UV.x) * give));\n	nrm = (MODELVIEW_MATRIX")
	var out := Shader.new(); out.code = c; _shaders["g636"] = out
	return out

## the hedges' own copy of g636's material
static func stiff(m: ShaderMaterial) -> ShaderMaterial:
	if not on(): return m
	if not _shaders.has("hedge"): _shaders["hedge"] = m.duplicate(); (_shaders["hedge"] as ShaderMaterial).set_shader_parameter("give", 0.25)
	return _shaders["hedge"]

## react495's rustle: the hedges (0 = plant); the stems and ground cover are under blooms that rustle already
static func kind(m: ShaderMaterial) -> int:
	return 0 if m.get_shader_parameter("give") != null else -1

## before the title goes: the materials there are by then, so nothing is prepared in the middle of play
static func early(L: Node) -> void:
	if not on(): return
	for i in 3:      # a new plain material sets its own shader a frame late
		await L.get_tree().process_frame
		if preload("res://scripts/level/f1159/f1159.gd").gone(L): return
	for m in (load("res://scripts/level/mat500/mat500.gd")._made as Dictionary).values():
		if m is StandardMaterial3D: take(m)
	var p = (load("res://scripts/level/blossom592/blossom592.gd")._kept as Dictionary).get("paint")
	if p is StandardMaterial3D: p.set_meta("i659", true); take(p)
	if OS.get_cmdline_user_args().has("--i659-log"): print("[i659] ", stats, " ", _shaders.keys())
