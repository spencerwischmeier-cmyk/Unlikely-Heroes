## The compatibility renderer (web, phones) has room for only 4096 shader instance-uniform slots in all.
## The ground, garden and Crane Yard steel shaders between them want more than that once every area is
## built, and the pieces past the limit then read another piece's values (wrong bevels and chipping).
## On that renderer the two box-bevel shaders are loaded with `box_half` turned into a constant, so their
## pieces fall back to the shaders' own noise-only wear (multimesh unit boxes keep their bevels) and use
## no slots; the ground keeps its slots. Forward+ is untouched. `--no-compat-slots` turns this off.

static var _cache := {}
static var _on := -1

static func on() -> bool:
	if _on == -1:
		_on = 1 if RenderingServer.get_current_rendering_method() == "gl_compatibility" \
			and not OS.get_cmdline_user_args().has("--no-compat-slots") else 0
	return _on == 1

## the shader at `path`, with its `instance uniform vec3 box_half` made constant on the compat renderer
static func shader(path: String) -> Shader:
	var sh: Shader = load(path)
	if not on(): return sh
	if _cache.has(path): return _cache[path]
	var code := sh.code.replace("instance uniform vec3 box_half = vec3(0.0);", "const vec3 box_half = vec3(0.0);")
	if code == sh.code: return sh
	var s2 := Shader.new(); s2.code = code
	_cache[path] = s2
	return s2

## set box_half only where the shader still has it
static func set_box_half(g: GeometryInstance3D, half: Vector3) -> void:
	if not on(): g.set_instance_shader_parameter("box_half", half)
