extends Node
## cloud534 (level 1, PC): the high clouds that drift over the islands (atmos495 `high`) were drawn as smooth ovals of one
## grey, so from any deck the sky held a row of pills. Same clouds, same places and drift; their shader (sky.gd PUFF as
## sky429 patched it, on atmos495's own material) now gives each puff a billowed edge, a flatter underside and light on
## the side toward the sun. Nothing per frame, nothing added.
## `--no-cloud534` leaves them as they were, `--cloud534-log` says what was done.

const Flake := preload("res://scripts/level/flake265/flake265.gd")
const O629 := preload("res://scripts/level/o629/o629.gd")
const FROM := ["	float n = fbm(UV * 3.0 + seed * 17.0 + TIME * 0.01);",
	"	float blob = 1.0 - smoothstep(0.35, 1.0, length(uv * vec2(1.0, 1.4)) + (n - 0.5) * 0.7);",
	"	float top = clamp(0.5 - uv.y * 0.6 + (n - 0.5) * 0.4, 0.0, 1.0);"]
# uv.y runs down. The noise is read in square units (a puff is about 1.8 times wider than high)
const TO := ["""	vec2 c534_p = uv * vec2(1.8, 1.0) * 1.1 + seed * 57.0;
	vec2 c534_w = vec2(fbm(c534_p * 0.8 + TIME * 0.008), fbm(c534_p * 0.8 + 7.3)) - 0.5;
	c534_p += c534_w * 1.3;
	float n = fbm(c534_p + vec2(TIME * 0.006, 0.0));
	float c534_l = fbm(c534_p + c534_sun * 0.38 + vec2(TIME * 0.006, 0.0));""",
	"""	float c534_r = length(vec2(uv.x, uv.y * (uv.y > 0.0 ? 1.9 : 1.15)));
	float c534_d = (0.8 - c534_r) * 1.2 + (n - 0.47) * 1.9;
	float blob = smoothstep(0.0, 0.7, c534_d) * (1.0 - smoothstep(0.78, 0.97, c534_r));""",
	"""	float top = clamp(0.62 - uv.y * 0.75 + (n - c534_l) * 2.6 - smoothstep(0.5, 1.3, c534_d) * 0.12, 0.0, 1.0);"""]
static var _log := OS.get_cmdline_user_args().has("--cloud534-log")

func _ready() -> void:
	_go()

func _go() -> void:
	# atmos495 builds its clouds once sky429 has patched the puff shader
	for i in 40:
		if not await Flake.wait(self, 0.5): return
		var hi := get_parent().find_child("Atmos495High", true, false) as GeometryInstance3D
		if hi == null: continue
		var ok := apply(hi.material_override as ShaderMaterial)
		if _log or not ok: print("[cloud534] ", "high clouds reshaped" if ok else "the puff shader has changed, clouds left as they were")
		return
	if _log: print("[cloud534] no high clouds here")

static func apply(m: ShaderMaterial) -> bool:
	if m == null or m.shader == null: return false
	var code := O629.plain(m.shader.code)
	for t: String in FROM: if not code.contains(t): return false
	for i in FROM.size(): code = code.replace(FROM[i], TO[i])
	code = O629.high(code)
	code = code.replace("varying float seed;", "varying float seed;\nuniform vec3 c534_dir = vec3(0.0, 1.0, 0.0);\nvarying flat vec2 c534_sun;")
	code = code.replace("	seed = INSTANCE_CUSTOM.x;", "	seed = INSTANCE_CUSTOM.x;\n	vec2 c534_s = (VIEW_MATRIX * vec4(c534_dir, 0.0)).xy;\n	c534_sun = vec2(c534_s.x, -c534_s.y) / max(length(c534_s), 0.35);")
	var keep := {}
	for p in m.shader.get_shader_uniform_list(): keep[p.name] = m.get_shader_parameter(p.name)
	var sh := Shader.new(); sh.code = code
	m.shader = sh
	for k in keep: if keep[k] != null: m.set_shader_parameter(k, keep[k])
	var sun = Game.main.get("sun") if Game.main else null
	if sun is DirectionalLight3D: m.set_shader_parameter("c534_dir", (sun as DirectionalLight3D).global_transform.basis.z)
	return true
